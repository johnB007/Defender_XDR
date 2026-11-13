import json
import time

import azure.functions as func
from azure.core.exceptions import HttpResponseError, ResourceNotFoundError

from azure_adapter import Mde, Settings, Store
from completion import Completion
from oscar import ApiError, Engine, GateError, TERMINAL

app = func.FunctionApp(http_auth_level=func.AuthLevel.ANONYMOUS)


def services():
    settings = Settings()
    return settings, Store(settings)


def public_state(key, state):
    return {"jobKey": key, "state": state["state"],
            "verified": state["state"] in ("Verified", "Completed"),
            "hold": state["hold"], "receipts": state["receipts"],
            "completion": state.get("completion", {}),
            "error": state.get("error")}


@app.route(route="jobs", methods=["POST"])
def submit(req: func.HttpRequest) -> func.HttpResponse:
    settings, store = services()
    try:
        settings.authorize(req.headers)
        if len(req.get_body()) > 4096:
            raise GateError("Request exceeds bound")
        binding = settings.bind(req.get_json())
        key = store.admit(binding)
        return func.HttpResponse(json.dumps({"jobKey": key, "state": "Accepted"}), status_code=202,
                                 mimetype="application/json")
    except GateError:
        return func.HttpResponse("Request rejected", status_code=403)
    except ValueError:
        return func.HttpResponse("Invalid JSON", status_code=400)
    finally:
        store.close()


@app.route(route="jobs/{key}", methods=["GET"])
def status(req: func.HttpRequest) -> func.HttpResponse:
    settings, store = services()
    try:
        settings.authorize(req.headers)
        key = req.route_params["key"]
        state = store.read(key)
        return func.HttpResponse(json.dumps(public_state(key, state)), mimetype="application/json")
    except GateError:
        return func.HttpResponse("Request rejected", status_code=403)
    except ResourceNotFoundError:
        return func.HttpResponse("Not found", status_code=404)
    finally:
        store.close()


@app.queue_trigger(arg_name="message", queue_name="oscar-work", connection="OscarQueue")
def worker(message: func.QueueMessage):
    settings, store = services()
    key = message.get_body().decode()
    try:
        with store.locked(key) as (state, save, alive):
            if state["state"] in TERMINAL:
                return
            api = Mde(settings, store.credential)
            try:
                settings.bind(state["binding"])
                store.require_private()
                def active():
                    alive()
                    if time.time() >= state["deadline"]:
                        raise GateError("Job deadline reached")
                if state["state"] == "Verified":
                    completion = Completion(store)
                    try:
                        completion.step(state, save)
                    finally:
                        completion.close()
                else:
                    Engine(api, lambda binding, part: store.evidence(binding, part, active),
                           settings.root).step(state, save)
            except ApiError as error:
                state["readRetries"] = state.get("readRetries", 0) + 1
                if error.status in (429, 500, 502, 503, 504) and state["readRetries"] <= 8:
                    state["due"] = time.time() + min(300, 15 * 2 ** state["readRetries"])
                else:
                    state["state"], state["error"] = "Uncertain", "Accepted action requires reconciliation"
                save(state)
            except Exception:
                state["state"], state["error"] = "Failed", "Retrieval stopped; preserve evidence and review journal"
                save(state)
            finally:
                api.session.close()
    except HttpResponseError as error:
        if error.status_code != 409:
            # Do not log SDK exception text, URLs, response content or tokens.
            raise RuntimeError("Storage job processing failed") from None
    finally:
        store.close()


@app.timer_trigger(arg_name="timer", schedule="0 * * * * *", use_monitor=True)
def recovery(timer: func.TimerRequest):
    _, store = services()
    # This is delivery of durable work, not a second orchestration workflow.
    # Duplicate queue messages are safe under a renewable per job Blob lease.
    try:
        for key in store.due():
            store.enqueue(key)
    finally:
        store.close()
