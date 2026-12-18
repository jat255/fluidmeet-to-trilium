# fluidmeet-to-trilium

Adds an AI summary of each [FluidVoice](https://github.com/altic-dev/Fluid-oss) meeting to that day's [Trilium](https://github.com/TriliumNext/Trilium) day note.

Every 5 minutes, a launchd job checks for finished meetings. For each new one, it sends the transcript to Claude Code or Codex and appends the summary to the end of the day note as a collapsible section. If the day note does not exist yet, Trilium creates it in your journal, the same way the "Today's Journal Note" button does.

Everything except the summary request stays on your Mac: FluidVoice records and transcribes locally, and Trilium is the desktop app.

## Requirements

- macOS on Apple Silicon, with FluidVoice in `/Applications` and meeting sharing turned on (FluidMeet settings → Integrations)
- Trilium desktop app, running when the job runs
- [Claude Code](https://docs.claude.com/en/docs/claude-code) or [Codex CLI](https://github.com/openai/codex), signed in. The script uses Claude Code when both are installed; set `FLUIDMEET_AGENT=codex` to use Codex.
- [uv](https://docs.astral.sh/uv/) on the `PATH` set in the launchd plist (`/opt/homebrew/bin` by default)

## Install

1. In Trilium, create a token (Options → ETAPI → Create new ETAPI token) and save it in Keychain:

   ```sh
   security add-generic-password -U -a "$USER" -s trilium-etapi -l "Trilium ETAPI token" -w
   ```

   The command prompts for the token.

2. Run `./install.sh`. It links the script into `~/.local/bin` and loads the launchd job.

To stop the job: `launchctl bootout gui/$(id -u)/local.fluidmeet-to-trilium`.

## Use

- `fluidmeet-to-trilium` processes new meetings now.
- `fluidmeet-to-trilium --dry-run` prints the summaries and changes nothing.
- `fluidmeet-to-trilium --redo ID [ID ...]` writes these meetings' summaries again now. A section you edited in Trilium is left alone.
- The log is `~/Library/Logs/fluidmeet-to-trilium.log`.
- macOS notifications tell you when a summary starts, when a section is added to or updated in Trilium, when a section is not updated because you edited it, and when a meeting fails. A failure notifies once, and again only when the error changes. The notifications come from Script Editor, so allow notifications for Script Editor in System Settings if none show. Set `FLUIDMEET_NOTIFY=0` to turn them off.

Settings are environment variables, listed at the top of [`fluidmeet-to-trilium`](fluidmeet-to-trilium). To set them for the scheduled job, add them to `EnvironmentVariables` in [the plist template](launchd/local.fluidmeet-to-trilium.plist.in) and run `./install.sh` again.

## Voiceprints

[`fluidmeet-voices`](fluidmeet-voices) computes voiceprints (256 numbers per few seconds of speech, never audio) for the speakers you named in FluidVoice, with the [WeSpeaker](https://github.com/wenet-e2e/wespeaker) model through [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx). Everything runs on your Mac. It reads audio from FluidVoice's Meetings folder, so it works only while FluidVoice keeps the audio (FluidMeet settings → Keep recordings, 7 days by default).

- `fluidmeet-voices learn [MEETING_ID ...]` learns from these meetings, or from every meeting that still has audio. Learning a meeting again replaces its earlier voiceprints, so run it after you rename speakers. Turns that do not sound like the same person in your other meetings are left out.
- `fluidmeet-voices match MEETING_ID` prints which unnamed speakers sound like a known person.
- `fluidmeet-voices people` lists the people it knows and how well their voiceprints agree between meetings.
- `fluidmeet-voices alias NAME PERSON` treats NAME as another name for PERSON, for example the full name FluidVoice takes from your calendar. Voiceprints learned under either name belong to PERSON, and summaries use PERSON's name. `fluidmeet-voices unalias NAME` undoes it. When a new name sounds like someone already known, the job's log suggests the alias command.
- `fluidmeet-voices forget NAME` removes a person.

The store is `~/.local/share/fluidmeet-to-trilium/voices.json`.

The scheduled job uses it before each summary: it learns the voices of the speakers named in the meeting, then names unnamed speakers whose voice it knows. Each summary starts with a line that lists the speakers and says whether each name was entered in FluidVoice, recognized by voice, or not identified. A speaker is named only when the voice scores at least 0.70 and beats the next closest person by 0.25. When you later name the speaker yourself, your name replaces the match. If voice matching fails, the summary is written without it.

## Behavior

- A meeting is summarized 10 minutes after it ends, so you can fix speaker names in FluidVoice first.
- Each meeting is added once. The script records added meetings in `~/.local/state/fluidmeet-to-trilium/done.json`, and skips a meeting whose id is already in the day note. A summary you delete from Trilium is not added again.
- When you rename speakers or the meeting in FluidVoice later (for example, after back-to-back meetings), the summary is written again and replaces the meeting's section. This happens once the names have stayed the same for 10 minutes, so one renaming session costs one new summary. A section you edited in Trilium is left alone; the log says so.
- When the summary or Trilium fails, the meeting is retried on the next run. Other meetings are not affected.
- A meeting goes in the day note for the day it started.
- Text in a transcript should not be able to make the agent do anything other than write the summary. Claude Code runs with no tools, MCP servers, or hooks. Codex cannot turn off its shell tool, so it runs in an empty folder with its read-only sandbox (no file writes, no network) and no MCP servers. It can still read files on your Mac.

## Known limits

- Trilium's API replaces a note's whole content, so the script reads the day note, adds the summary, and saves it. An edit you make to that day note at the same moment can be lost.
- A meeting that always fails is retried every run, with a new summary request each time. An expired login (for example, AWS SSO credentials for Codex on Bedrock) fails every meeting until you sign in again.
- Notes you add in FluidVoice after a summary is added do not update Trilium. Only speaker names and the meeting title do.
- A rewrite replaces the whole section, so it only happens when the section's text is unchanged since the script wrote it. Expanding or collapsing it does not count as a change.
- Only meetings from the last 7 days are checked. Run once with `FLUIDMEET_SINCE=30d` to catch up after a long gap.
