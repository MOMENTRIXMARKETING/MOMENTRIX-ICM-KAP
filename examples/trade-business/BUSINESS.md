# EXAMPLE Trade Business - Business

EXAMPLE. Every name, number and system here is invented. This is a worked workspace, not a real company.

What this business does, function by function. This file is the index: the root `CONTEXT.md` routes here, and every row routes to a folder.

## The Five Questions

1. How does money come in? Enquiries by phone and web form become quoted jobs.
2. How is the thing you sell made or done? A crew does the job on site on a booked day.
3. How do you get paid, and what happens when you are not? An invoice per stage; a reminder at seven days, a call at fourteen.
4. Who do you pay, and when? Suppliers at month end, crews weekly.
5. What must you comply with? Licence and insurance kept current; a signed quote before work starts.

## Functions

| Folder | Purpose | Trigger | Owner | Judged on |
|---|---|---|---|---|
| `leads/` | Answer every enquiry and book the site visit | an enquiry arrives | office | minutes to first reply |
| `quoting/` | Price the job and send the quote | a site visit is done | estimator | quotes won out of quotes sent |
| `scheduling/` | Book the crew and the materials | a quote is accepted | supervisor | jobs started on the day promised |
| `invoicing/` | Bill each stage and chase it until paid | a stage is signed off | office | days from invoice to paid |

## Connections

Never a password, a key or a token here: only that the connection exists and who holds it.

| System | Used for | Functions | Status |
|---|---|---|---|
| EXAMPLE web form | enquiries | `leads` | connected |
| EXAMPLE calendar | site visits and crew days | `leads`, `scheduling` | connected |
| EXAMPLE accounts package | quotes, invoices, payments | `quoting`, `invoicing` | connected |

## Roles

A role is a seat, not a person: the name beside it can change.

| Role | Who | Functions |
|---|---|---|
| office | EXAMPLE agent | `leads`, `invoicing` |
| estimator | EXAMPLE person | `quoting` |
| supervisor | EXAMPLE person | `scheduling` |
