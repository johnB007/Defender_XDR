# Oscar notification bridge

Deployed and Enabled for the explicitly approved commercial workstation proof.
No email runtime acceptance is claimed until the new job completes.

This minimal Consumption workflow reuses an existing authorized Office 365
Outlook connection. It has no inline JavaScript, integration account,
new compute hosting, managed identity or role assignment.

The approved operator calls a restricted Request trigger after the workstation
has independently verified the new job. SAS trigger authentication is disabled.
The deployment fixes the recipient and device. Request content contains only
the canonical job ID and bounded counts, not arbitrary subjects, HTML,
recipients, evidence bytes, URLs or credentials.

The email explicitly attributes verification to the authenticated driver.
Connector success means `ConnectorAccepted`, not delivered mail. Microsoft
documents that Send an email V2 does not return a message ID. A separate
correlated Sent Items or recipient evidence read is still required.

## Preparation and execution boundaries

State defaults to Disabled. Supply the verified existing connection ID,
operator object ID, recipient and lab device before provider validation.
Do not create a replacement connection or expand mailbox permissions.
This intentionally reuses the already authorized connector rather than
creating one connection resource per template.

The workstation must persist notification Attempting before invoking the
trigger and must never retry an uncertain POST. The workflow disables action
retries but does not implement a persistent replay journal. Directly invoking
the trigger twice can send two messages. An ambiguous connector result needs
reconciliation, not another send. The synchronous Response workflow does not
enable Request concurrency control. It does not guarantee deduplication.

The existing connection authenticated principal and connection test are
verified separately. They do not prove this workflow can execute or send mail.
No Government acceptance is implied by a commercial validation.

## Local checks

Run `python Test-Notify.py`. Provider validation is a separate step and never
authorizes deployment or sending a message. Deploy only after the user approves
the exact workflow and existing connection use.

All 11 local contract checks passed. ARM provider validation against SOC-Central
returned Succeeded for the Disabled workflow using the existing verified
connection. After explicit user approval, the workflow was deployed Enabled
and its exact definition, operator authentication policy, fixed recipient and
existing connection were independently read back.
An incremental deployment preview reported only creation of Oscar-Notify;
all other existing resources were ignored, not modified.

Deployment exposed restrictions not rejected by provider validation:
ParseJson and Response accept secureData inputs only, and synchronous Response
does not support Request concurrency control. These settings were corrected,
the template was validated again, and the final deployment succeeded.

## Deployment references

These buttons target repository main. Local files are not published and the
buttons are not proof that this template exists remotely.

[![Deploy to Azure](https://aka.ms/deploytoazurebutton)](https://portal.azure.com/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2FjohnB007%2FDefender_XDR%2Fmain%2FPlaybooks%2FOscar-Notify%2Fazuredeploy.json)
[![Deploy to Azure Gov](https://raw.githubusercontent.com/Azure/azure-quickstart-templates/master/1-CONTRIBUTION-GUIDE/images/deploytoazuregov.svg)](https://portal.azure.us/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2FjohnB007%2FDefender_XDR%2Fmain%2FPlaybooks%2FOscar-Notify%2Fazuredeploy.json)

## Connector reference

https://learn.microsoft.com/connectors/office365/#send-an-email-v2
