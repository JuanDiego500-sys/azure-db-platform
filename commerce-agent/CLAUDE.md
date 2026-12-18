# CLAUDE.md: RBK sales agent demo on azure-db-platform

## Who I am and how we work

I'm Juan Diego. This repo is my azure-db-platform project: Terraform, GitHub Actions and Kubernetes on Azure. I want to build and understand every piece myself, with your help.

- Explain what you are about to do and why before you change infrastructure.
- Show me the plan before any `terraform apply`, `kubectl delete`, ArgoCD sync or anything that costs money or can't be undone, and wait for my OK.
- Keep code, comments and docs in English.
- Prefer small, reviewable commits with clear messages.
- When something fails, show me the error and your diagnosis before trying a fix.

## Goal for this session (one day)

A working demo to show the RBK Tech team on Tuesday:

1. **Atomic CRM** (MIT license) running in my Kubernetes cluster with RBK branding.
2. **Quickly** (MIT license, cold email tool) running in the same cluster.
3. **Claude as the sales assistant**, connected to both apps through MCP, able to:
   - read and update contacts, companies, deals and notes in the CRM;
   - create and launch a small email sequence in Quickly;
   - read replies, classify them (interested, not now, unsubscribe, wrong person, out of office), draft an answer and log the conversation in the CRM.
4. An end-to-end test sending only to my three test addresses.

This is a demo, not production. Optimize for something that works and that I understand.

## What already exists

- azure-db-platform: Terraform for an Azure VM with Kubernetes, GitHub Actions that run `terraform apply`, ArgoCD for deployments, k9s for inspection, secrets in Azure Key Vault.
- Budget: about 100 USD of Azure student credit. Stop or scale down the VM when we are not using it.

**First task:** explore the repo and tell me in a few lines how it is organized (Terraform modules, workflows, ArgoCD apps, Kubernetes flavor, VM size). Do not change anything yet. If the VM has less than 8 GB of RAM, tell me before we deploy Supabase.

## Components to deploy

### Atomic CRM
- Source: https://github.com/marmelab/atomic-crm (React, shadcn/ui, Supabase, Postgres).
- Create my own repo from the template, add RBK logo, colors and name.
- Backend is Supabase. Options, in this order:
  1. Self-hosted Supabase in the cluster with the community Helm chart (supabase-community/supabase-kubernetes), as an ArgoCD app.
  2. If that eats more than about 2 hours, use the Supabase Cloud free tier for the demo and keep only the frontend in the cluster. Tell me before switching.
- Frontend: build a container image in GitHub Actions, push to GHCR, deploy with ArgoCD.
- MCP: https://github.com/marmelab/atomic-crm-mcp. It relies on the Supabase OAuth 2.1 server. Check early whether that works with self-hosted Supabase; this is the main risk of the day.

### Quickly
- Source: https://github.com/AbdelftahZowail/Quickly (FastAPI, React, Postgres, MIT).
- Build backend and frontend images in GitHub Actions if no images are published, push to GHCR, deploy with ArgoCD. Use the cluster ingress instead of Caddy.
- Sending mailbox for the demo: my Gmail through SMTP with an app password. No Microsoft Graph today.
- MCP endpoint: `/api/mcp` (Streamable HTTP), usually connected through `mcp-remote`.

### Shared rules
- One namespace per app: `crm` and `outreach`.
- All secrets in Key Vault or Kubernetes secrets, never committed.
- Expose nothing publicly unless needed. For the demo prefer `kubectl port-forward` and connect Claude Code to localhost. If a public URL is needed, use HTTPS and restrict the source IP to mine.
- Data model in the CRM must include, at minimum: contact, company, deal, conversation, data consent (yes/no, date, channel, text shown) and do-not-contact flag.

## Claude as the sales assistant

Connect both MCP servers to Claude Code:

```bash
claude mcp add --transport http atomic-crm <ATOMIC_CRM_MCP_URL>/mcp
claude mcp add quickly -- npx mcp-remote <QUICKLY_URL>/api/mcp --header "Authorization: Bearer <QUICKLY_API_KEY>"
```

Check the exact flags against each project's README before running.

Behavior rules for the assistant during the demo:
- **Suggestion mode:** it drafts every reply and I approve it before it is sent.
- It only sends to these test addresses: `<TEST_EMAIL_1>`, `<TEST_EMAIL_2>`, `<TEST_EMAIL_3>`. Refuse anything else.
- Before any send, check the do-not-contact flag in the CRM. An unsubscribe reply sets the flag immediately and stops the sequence.
- Every action is logged in the CRM as a note on the contact: what was sent, when, and why.
- No real RBK data and no data from the Fortinet or SolarWinds bases.

## Order of work and checkpoints

1. Repo exploration and summary. **Checkpoint:** I confirm the plan.
2. Namespaces, secrets and ArgoCD app skeletons.
3. Supabase plus Atomic CRM running, with sample data and RBK branding. **Checkpoint:** I open it in the browser.
4. Quickly running and connected to my Gmail. **Checkpoint:** one test email arrives.
5. Both MCP servers connected to Claude Code. **Checkpoint:** Claude lists CRM contacts and Quickly campaigns.
6. End-to-end test: create 3 test contacts, launch a 2-step sequence, reply from one inbox, Claude classifies the reply, drafts an answer and logs it in the CRM.
7. Security pass: exposed ports, secrets, default passwords, dependency warnings. Write findings in `docs/security-notes.md`.
8. Short `docs/demo.md` with what was built, how to start and stop it, and known limits.

## Definition of done

- Both apps run in the cluster and survive a pod restart.
- Claude can read and write the CRM and drive Quickly through MCP.
- The end-to-end test works with my three addresses.
- No secret is in the repo and nothing is open to the internet without HTTPS and an IP restriction.
- I can explain every step to the team.

## Out of scope today

Production hardening, multi-tenant setup, Microsoft 365 mailboxes, the separate sending domain, warmup, and real prospect data.
