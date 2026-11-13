# Customers

Everyone who booked (sprint 3a, `docs/build-15.md` 4.1 and 5.3): a customer is a won lead, and the app uses
the won lead's id as the customer's id. The list reads the view `customer_list` (security invoker: row security
decides who sees which customer and which of its columns are filled); the customer page reads, each under its
own table's row security, the view's row, the lead itself, the `customers` row (every staff member reads it),
`job_list`, `documents`, `job_money`, `service_tickets`, the leads the customer referred
(`leads.referrer_customer_id`) and `customer_referrals` (counts, every staff member). Nothing here changes
anything: the page's buttons call, open WhatsApp or Maps, or open the job or the lead for those who may, so the
module is the same for View everything (the Founder). Phone and Windows.

## Routes

`customers_routes.dart` gives `customersRoutes`, placed inside the app's ShellRoute by `router.dart`.

| Path | Screen |
| --- | --- |
| `/customers` | `CustomersScreen`: search (name, phone, area, job or consumer number) and the filters by the latest job's stage, the DISCOM and how they pay; a list on the phone (from More), a table on Windows |
| `/customers/:id` | `CustomerScreen`: one customer by the id of their won lead |

## Files

| File | What it does |
| --- | --- |
| `customers_models.dart` | `CustomerRow` (a `customer_list` row and its line), `CustomerFilter` with `customerMatches` and `filterCustomers`, `CustomerJob`, `CustomerDocument`, `CustomerMoney` (`job_money`), `CustomerTicket`, `CustomerReferral`, `CustomerPage` (what the page shows, the contact and connection facts from whichever row has them), and the words (stages, pay way, DISCOM, rupees) |
| `customers_repository.dart` | The reads, the error words, `customerListProvider` and `customerPageProvider` (live) |
| `customers_screen.dart` | The list, phone and Windows; `CustomerStageTile` |
| `customer_screen.dart` | The customer page, phone and Windows |
| `customers_routes.dart` | The routes above |

## The page

- **The head**: the name, the latest job's number and stage, the area, when won; the pay way, the DISCOM and
  the money due as tags; Call, WhatsApp, Maps and Lead as quick actions (one the person cannot use is drawn
  disabled: no number, no address, a lead not open to them). Windows: WhatsApp, Maps and Open the lead.
- **Jobs**: the latest job's nine stages (the stepper; with names on Windows) and every job with its number,
  stage, size, pay way, since when and the next step; a job opens its page (`/jobs/:id`). Someone who cannot
  open the job (the telecaller) sees the view's stage line only.
- **Money**: due now, received of what the customer owes, the bank's part on a loan, credit and refunds, all
  jobs together (`job_money`); without the money rights the page says so.
- **Documents**: each document of the jobs with its status, and how many are in; without the right, a line.
- **Service**: the tickets, open first, with their owner and due date (late in red).
- **Contact**: every number, the second contact, the address with its landmark (Maps).
- **Connection**: DISCOM, consumer number, name on the bill, sanctioned load, phase, connection, units and bill
  a month, how they pay and the bank.
- **Referrals**: how many leads the customer referred and how many were won, and the referred leads the
  person may see (each opens its lead).

## Live

`customerListProvider` watches `leads` (won ones), `jobs`, `payment_steps`, `collections` and
`service_tickets`; `customerPageProvider` watches the customer's lead, its jobs and what hangs on them
(`documents`, `payment_steps`, `collections`, `service_tickets`) and the leads that name a referrer.
