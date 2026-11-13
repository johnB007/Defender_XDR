"use strict";
// Real engine + launcher expressions in a deterministic synthetic DOM.
// Used only by Test-AutomatedWorkflow.ps1. No browser, credentials or cloud.
const vm = require("node:vm"), readline = require("node:readline");
const scenario = process.env.MDE_WORKFLOW_SCENARIO || "Success";
const origin = process.env.MDE_WORKFLOW_CLOUD === "DoD" ? "https://security.apps.mil" : "https://security.microsoft.com";
const all = [], portal = [], timers = new Set();
let queryClicks = 0, startClicks = 0, responseSequence = 10;
class Element {
  constructor(tag, doc) {
    this.tagName = tag; this.doc = doc; this.children = []; this.listeners = {};
    this.attributes = {}; this.style = {}; this._text = ""; this.value = "";
    this.disabled = false; this.checked = false; this.hidden = false; this.connected = true;
    all.push(this);
  }
  get textContent() { return this._text + this.children.map(e => e.textContent).join(""); }
  set textContent(t) { this._text = String(t); this.children = []; }
  get isConnected() { return this.connected; }
  appendChild(e) { e.parent = this; this.children.push(e); return e; }
  attachShadow() { return this.shadowRoot = new Element("shadow", this.doc); }
  setAttribute(k,v) { this.attributes[k] = String(v); }
  getAttribute(k) { return this.attributes[k] ?? null; }
  addEventListener(k,f) { (this.listeners[k] ||= []).push(f); }
  dispatchEvent(e) { for(const f of this.listeners[e.type] || []) void f(e); return true; }
  click() {
    if(this.disabled) return; // Native .click() also invokes hidden controls.
    if(this.id === "controller-start") startClicks++;
    for(const f of this.listeners.click || []) void f({target:this});
  }
  focus() {}
  remove() { this.connected = false; if(this.parent) this.parent.children=this.parent.children.filter(e=>e!==this); }
  getClientRects() { return this.hidden || !this.connected ? [] : [{x:0,y:0,width:100,height:30}]; }
  compareDocumentPosition(other) { return this.order < other.order ? 4 : this.order > other.order ? 2 : 0; }
  descendants() { return this.children.flatMap(e => [e,...e.descendants()]); }
  getElementById(id) { return this.descendants().find(e => e.id===id) || null; }
  querySelector(selector) {
    if(selector==="h2 + p") {const i=this.children.findIndex(e=>e.tagName==="h2");return this.children[i+1] || null;}
    return this.querySelectorAll(selector)[0] || null;
  }
  querySelectorAll(selector) {
    const nodes=this.descendants();
    if(selector==='textarea[aria-label="Editor content"][aria-autocomplete="both"]')
      return nodes.filter(e=>e.tagName==="textarea"&&e.getAttribute("aria-label")==="Editor content"&&e.getAttribute("aria-autocomplete")==="both");
    if(selector==='span.ms-Dropdown-title')
      return nodes.filter(e=>e.tagName==="span"&&e.getAttribute("class")==="ms-Dropdown-title");
    if(selector.startsWith("#")) return nodes.filter(e=>e.id===selector.slice(1));
    return nodes.filter(e=>selector.split(",").includes(e.tagName));
  }
}
class Input extends Element {
  get value() { return this._value || ""; }
  set value(v) { this._value=String(v); }
}
const document = {
  readyState:"complete",
  downloads: [],
  createElement(tag) { return tag==="input" ? new Input(tag,this) : new Element(tag,this); },
  getElementById(id) { return all.find(e=>e.connected && e.id===id) || null; },
  querySelectorAll(selector) {
    if(selector==='input[type="text"][placeholder="Type request path"]') return portal.filter(e=>e.kind==="path");
    if(selector==='[role="combobox"][aria-label="Method"]') return portal.filter(e=>e.kind==="method");
    if(selector==='button,[role="button"]') return portal.filter(e=>e.kind==="run");
    if(selector==='h1,h2,h3,h4,label,span,div') return portal.filter(e=>e.kind==="heading");
    if(selector==='.monaco-editor[data-uri]') return portal.filter(e=>e.kind==="editor");
    if(selector==='[role="option"]') return portal.filter(e=>e.kind==="option");
    return [];
  }
};
document.documentElement=new Element("html",document);
function field(kind,tag,text,order) {
  const e=document.createElement(tag);e.kind=kind;e.textContent=text;e.order=order;portal.push(e);return e;
}
const pathInput=field("path","input","",2);
pathInput.type="text"; pathInput.value="https://regional.invalid/api/";
pathInput.addEventListener("input",()=>{if(scenario==="RevertedPath")pathInput.value="https://regional.invalid/api/";});
const method=field("method","div","",1);
const methodTitle=document.createElement("span");methodTitle.setAttribute("class","ms-Dropdown-title");methodTitle.textContent=scenario==="PostMethod" ? "POST" : "GET";method.appendChild(methodTitle);
const caret=document.createElement("span");caret.textContent="\ue70d";method.appendChild(caret);
if(scenario==="AmbiguousMethodTitle"){const e=document.createElement("span");e.setAttribute("class","ms-Dropdown-title");e.textContent="GET";method.appendChild(e);}
method.setAttribute("role","combobox");method.setAttribute("aria-label","Method");
const option=field("option","div","GET",3);option.hidden=true;
method.addEventListener("click",()=>{method.setAttribute("aria-expanded","true");option.hidden=false;});
option.addEventListener("click",()=>{methodTitle.textContent="GET";method.setAttribute("aria-expanded","false");option.hidden=true;});
const requestEditor=field("editor","div","",20);requestEditor.setAttribute("data-uri","inmemory://model/2");
const requestTextarea=document.createElement("textarea");requestTextarea.setAttribute("aria-label","Editor content");requestTextarea.setAttribute("aria-autocomplete","both");requestEditor.appendChild(requestTextarea);
if(scenario!=="MissingResponseBoundary")field("heading","span","Response body:",30);
const responseEditor=field("editor","div","",40);responseEditor.setAttribute("data-uri","inmemory://model/10");
let requestBody='{"mustBeCleared":true}';
const requestModel={uri:"inmemory://model/2",getValue:()=>requestBody,setValue:v=>{requestBody=v;}};
const responseModel={uri:{toString:()=>responseEditor.getAttribute("data-uri")},getValue:()=>"response must not be modified",setValue:()=>{throw Error("Response editor modified.");}};
if(scenario==="AmbiguousPath") field("path","input","",4);
if(scenario==="AmbiguousEditor") {const e=field("editor","div","",21);e.setAttribute("data-uri","inmemory://model/99");}
if(scenario==="AmbiguousResponse")field("heading","span","Response body:",31);
if(scenario==="AmbiguousRequestTextarea"){const e=document.createElement("textarea");e.setAttribute("aria-label","Editor content");e.setAttribute("aria-autocomplete","both");requestEditor.appendChild(e);}
const run=field("run","button","Run query",5);
run.addEventListener("click",()=>{
  if(methodTitle.textContent!=="GET" || requestBody!=="" ||
     !/^https:\/\/(?:api\.security\.microsoft\.com|api-gov\.securitycenter\.microsoft\.us)\/api\/files\/[a-f0-9]{40}(?:[a-f0-9]{24})?$/.test(pathInput.value))
    throw Error("Query was not exact full URL GET with empty body.");
  queryClicks++;responseEditor.setAttribute("data-uri","inmemory://model/"+(++responseSequence));
});
if(scenario==="AmbiguousRun") field("run","button","Run query",6);
class LocalURL extends URL {}
LocalURL.createObjectURL=()=> "blob:synthetic";LocalURL.revokeObjectURL=()=>{};
const window = {top:null,addEventListener(){},removeEventListener(){},
  monaco:{editor:{getModels:()=>[responseModel,requestModel]}},
  fetch(){throw Error("Engine attempted direct fetch instead of API Explorer.");}};
window.top=window;
const context=vm.createContext({
  window,document,location:{origin},HTMLInputElement:Input,
  Event:class {constructor(type,options){this.type=type;Object.assign(this,options);}},
  getComputedStyle:()=>({visibility:"visible",display:"block"}),
  URL:LocalURL,Blob,TextDecoder,TextEncoder,Uint8Array,AbortController,TypeError,
  performance:{now:()=>performance.now()},
  MutationObserver:class {observe(){}disconnect(){}},
  setTimeout:(f,ms)=>{const t=setTimeout(()=>{timers.delete(t);f();},ms);timers.add(t);return t;},
  clearTimeout:t=>{clearTimeout(t);timers.delete(t);}
});
function snapshot(value) {
  return {value,queryClicks,startClicks,lastMethod:methodTitle.textContent,lastUrl:pathInput.value,lastBodyEmpty:requestBody==="",
    directGetControlsHidden:!!document.getElementById("mde-local-hash-validator")?.shadowRoot?.getElementById("observed-url")?.parent?.hidden,
    responseUntouched:responseModel.getValue()==="response must not be modified"};
}
const rl=readline.createInterface({input:process.stdin,crlfDelay:Infinity});
rl.on("line",async line=>{
  try {
    const cmd=JSON.parse(line);
    const value=vm.runInContext(cmd.expression,context,{timeout:5000});
    const host=document.getElementById("mde-local-hash-validator");
    const start=host?.shadowRoot?.getElementById("controller-start");
    // Exactly one explicit Start click, simulated only in the local fixture.
    if(start && startClicks===0){
      start.click();
      if(scenario==="StopBeforeSetup")host.shadowRoot.getElementById("controller-stop").click();
    }
    if(scenario==="StopAfterOne" && queryClicks>=3 && cmd.expression.includes(".completeExplorer("))
      host.shadowRoot.getElementById("controller-stop").click();
    await Promise.resolve();await Promise.resolve();
    process.stdout.write(JSON.stringify(snapshot(value))+"\n");
  }catch(e){process.stdout.write(JSON.stringify({fixtureError:String(e.message)})+"\n");}
});
rl.on("close",()=>{for(const t of timers)clearTimeout(t);process.exit(0);});
