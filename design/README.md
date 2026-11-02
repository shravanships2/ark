# The Arka design

The approved screens, exported from the design canvas on 1 Nov 2026. The app must look like these.

- `boards/<Name>.png`: the rendered board, the reference to compare screenshots against.
  Phone boards are 390 px wide; Windows boards are 1366 px wide.
- `boards/<Name>.dc.html`: the board's markup. The class names map to the components in
  `app/lib/core/ui/` (`.tg` is a Tag, `.kp .k` a KPI card, `.tbl` the table, and so on).
- `css/arka-ui.css`: the design system (tokens, phone frame, Windows frame, components).
  `stg-phone-v3.css` and `stg-ui-v2.css` are the older sheets a few boards still use.
- `arka-icon.svg`, `arka-icon-1024.png`: the app icon. `stg-logo-600.png`: the ST Green logo.

Which board is which screen:

| Board | Screen |
| --- | --- |
| Main | Home (phone) |
| CheckIn, AttRequest, Profile, EOD, YourWeek, Score, LevelUp, Rules | Attendance and the person's own pages |
| MyDay, MyDayExec, TaskSheet, HelpRequest, TechCheck | My Day |
| Leads, Lead, CallOutcome, NoteSheet (before the Build 14 rework), AssignSheet, HelpAsk, BookSheet, SurveyVisit, VisitDoor, SiteSurvey, AfterSurvey, Requirement, QuoteTask, TechCheckAsk, JobWin | Leads (phone) |
| LeadPage, LeadDetails, CallDone, LogSheet, NextAction, CallNotice, LeadQueue, LeadQueueExec, AddLead, LeadWin | The Leads rework (Build 14, approved 2 Nov 2026): the lead page, its sheets, the queues and Add a lead; LeadWin is the lead page on Windows. These replace Leads, Lead, CallOutcome and NoteSheet |
| Pipeline, SurveyBoard, QuoteQueue, Team, Attendance, Money | Windows pages for the office |
| Jobs, Board, Job, Stage, Installation, Collect, CancelJob, Dispatch, SerialScanner | Jobs |
| Tracking, Message | The customer's web page and messages (not in the app) |
| Look, NameIcon, Process | Design references |
