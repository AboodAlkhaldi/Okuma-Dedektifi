# `src/application/`

**Layer:** Application (use cases)

## Rule
Imports **only** from `src/domain/`. Never from `src/infrastructure/` or `src/presentation/`.
When a use case needs to talk to a database or external service, it receives an interface
(from `src/domain/interfaces/`) as a parameter, never a concrete class.

## What lives here
One file per action. The file is named by the verb:

```
words/
  get-learn-queue.usecase.ts
  get-revision-queue.usecase.ts
  complete-word.usecase.ts
sessions/
  save-session.usecase.ts
  check-milestone.usecase.ts
character/
  award-xp.usecase.ts
  equip-item.usecase.ts
assignments/
  create-assignment.usecase.ts
  complete-assignment.usecase.ts
reports/
  generate-student-report.usecase.ts
  generate-teacher-report.usecase.ts
```

## Why
Use cases are the readable list of what the app *does*. A new developer
should be able to scan this folder and understand every action the system
supports.

Populated starting Stage 4.
