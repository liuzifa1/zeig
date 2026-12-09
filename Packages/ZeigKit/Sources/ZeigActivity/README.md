# ZeigActivity

The Live Activity's attributes, shared by the app and the widget extension (`Widgets/` at the
repository root), so the extension links only this and ZeigCore.

- `ArchiveActivityAttributes`: one activity for every compress and extract job. Its
  `ContentState` is ZeigCore's `OperationActivityState`, which adds the jobs up (and is tested
  there). `url` (`zeig://operations`) is where a tap on the activity goes: the progress sheet.
- `ArchiveActivityActions`: what the activity's buttons reach in the app. The stop button is an
  App Intent (`StopArchiveJobsIntent`, in `Widgets/` and compiled into the app too) that iOS runs
  in the app's process; it calls `stop`, which `OperationCenter` sets to stop every job.

The app side (starting, updating and ending the activity) is `OperationCenter` in ZeigDesign.
To change what the activity shows, change `OperationActivityState` and the views in
`Widgets/ArchiveActivityWidget.swift`.
