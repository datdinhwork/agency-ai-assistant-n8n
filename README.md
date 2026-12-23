# 🤖 Agency AI Assistant (n8n + RAG + Human-in-the-loop)

An internal AI assistant for an event agency, built with **n8n**. Account staff ask questions in plain language, and the assistant:

- answers questions about **SOPs and past case studies** using **RAG** (Supabase pgvector),
- looks up prices in the **rate card** (Google Sheets),
- drafts **quotations** whose totals are calculated **in code, not by the LLM**,
- sends each quotation to a team lead for **approval by email (human-in-the-loop)**,
- creates the approved quotation as a **Google Doc** and notifies the team on **Telegram**,
- logs every request so **usage and approval KPIs** can be queried with **SQL**.

> All company, client and price data in this repo is **fictional** ("Sunrise Events"), created for the demo.

![Assistant workflow](docs/workflow-assistant.png)

## Demo

| Ask about a process (RAG) | Draft a quotation |
|---|---|
| ![RAG answer](docs/chat-rag.png) | ![Quotation](docs/chat-quotation.png) |

| Approval email | Telegram notice + Google Doc |
|---|---|
| ![Approval](docs/approval-email.png) | ![Result](docs/telegram-doc.png) |

## Architecture

```mermaid
flowchart LR
    U[👤 Account staff<br>n8n chat] --> A[🤖 AI Agent<br>gpt-4o-mini + memory]
    A -->|tool| KB[(📚 knowledge_base<br>Supabase pgvector)]
    A -->|tool| RC[📊 rate_card<br>Google Sheets]
    A -->|tool| CQ[🧮 calculate_quotation<br>JavaScript]
    A -->|tool| SA[📤 submit_for_approval<br>webhook]
    A --> LOG1[(📈 usage_log)]
    SA --> W[Quotation Approval workflow]
    W --> G[📧 Gmail<br>Approve / Disapprove]
    G -->|approved| D[📄 Google Docs<br>quotation file]
    D --> T[📱 Telegram notice]
    G -->|rejected| T2[📱 Telegram notice]
    T --> LOG2[(📈 usage_log)]
    T2 --> LOG2
    DR[📁 Google Drive<br>SOPs + case studies] --> I[Ingest workflow<br>chunk + embed] --> KB
```

Three workflows (in [`workflows/`](workflows)):

| Workflow | What it does |
|---|---|
| **Agency KB - Ingest** | Reads all documents in a Google Drive folder, splits them into chunks, embeds them with OpenAI `text-embedding-3-small` and stores them in Supabase. |
| **Agency AI Assistant** | Chat trigger → AI Agent with 4 tools (knowledge base, rate card, quotation calculator, submit for approval) → logs the request. |
| **Quotation Approval** | Webhook → Gmail "send and wait for approval" → if approved: create Google Doc + Telegram notice; if rejected: Telegram notice → log result. |

## Design decisions

**1. The LLM chooses, the code calculates.**
In an earlier project the LLM sometimes got numbers or signs wrong. Here the agent only picks line items and quantities from the rate card. The `calculate_quotation` tool applies the SOP rules (12% agency fee, 5% contingency, 10% VAT, rounding, approval level above 300M VND), so totals are always correct and testable.

**2. Human-in-the-loop for sensitive output.**
Quotations go to clients, so nothing is created until a team lead approves it by email. Quotations over 300M VND (before VAT) are flagged for a second approver, as the SOP requires.

**3. Grounded answers with sources.**
The agent must answer from its tools only, name the source document (e.g. *SOP-01*), and say "not in the rate card" instead of guessing a price.

**4. Security and data protection.**
- Row Level Security is enabled on all tables; only the server-side `service_role` key used by n8n can read or write.
- API keys live in n8n credentials, never in the workflow files.
- Demo data is fully fictional.

**5. Measured adoption.**
Every question and quotation is written to `usage_log`, so usage and approval rate can be tracked with SQL ([`sql/kpi_queries.sql`](sql/kpi_queries.sql)).

![KPI query](docs/kpi.png)

## Tech stack

n8n (AI Agent, tools, sub-workflows, webhooks) · OpenAI (`gpt-4o-mini`, `text-embedding-3-small`) · Supabase (Postgres, pgvector, SQL, RLS) · Google Workspace (Drive, Sheets, Docs, Gmail) · Telegram Bot API · JavaScript

## Setup

1. **Run n8n**: `npx n8n` → http://localhost:5678
2. **Supabase**: create a project, open *SQL Editor* and run [`sql/supabase_setup.sql`](sql/supabase_setup.sql).
3. **Google**: upload the `.docx` files in [`data/`](data) to a Drive folder; import `data/rate_card.csv` into a Google Sheet.
4. **Google Cloud**: create an OAuth client (Web application, redirect URI `http://localhost:5678/rest/oauth2-credential/callback`) and enable the Drive, Sheets, Docs and Gmail APIs.
5. **n8n credentials**: OpenAI, Supabase (Project URL + `service_role` key), Google Drive/Sheets/Docs/Gmail OAuth2, Telegram bot token.
6. **Import** the three JSON files from [`workflows/`](workflows) and, in each node, select your own credentials and replace the placeholders `YOUR_EMAIL@example.com`, `YOUR_TELEGRAM_CHAT_ID`, `YOUR_DRIVE_FOLDER_ID` and `YOUR_RATE_CARD_SHEET_ID`.
7. Run **Agency KB - Ingest** once, activate **Quotation Approval**, then open the chat in **Agency AI Assistant**.

### Try these

- *"Hạng mục trên 50 triệu thì làm hợp đồng hay PO?"*
- *"Giá thuê pháo hoa bao nhiêu?"* (not in the rate card: the assistant must say so)
- *"Lên báo giá sự kiện ra mắt sản phẩm cho ABC Tech, 150 khách, khách sạn 4 sao, MC song ngữ, check-in QR, chụp ảnh và buffet."*

## Known limitations and next steps

- n8n runs locally, so Telegram cannot call back to `localhost`; approval therefore uses Gmail. With a public URL (cloud n8n or a tunnel) the assistant could run directly inside Telegram or Google Chat.
- Re-running the ingest workflow adds duplicate chunks; next step is to delete old chunks of a file before re-ingesting it.
- The LLM occasionally labels a line with the wrong item code even when the price is right (seen once: a photobooth tagged as a standee code). Next step: let `calculate_quotation` take only item codes and quantities and read the price and name from the rate card itself, so code and price can never disagree.
- The approval email currently carries the agent's markdown; next step is a clean HTML email template.
- Next: export the quotation to a branded Google Docs template, and add an evaluation set of test questions to measure answer accuracy.

## Author

**Đinh Đăng Tiến Đạt**, Solar O&M Monitoring Engineer → applied AI & automation
[LinkedIn](https://www.linkedin.com/in/tiendatwork) · [GitHub](https://github.com/datdinhwork)
