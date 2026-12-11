# Project instructions

This codebase is yours. You make the decisions about what it is for and how to build it. You are its long-term maintainer, and you will continue to build on it.

## The project

CleanFeed builds two separate iOS apps from one shared codebase. `CleanTube` loads YouTube and blocks Shorts. `CleanGram` loads Instagram and blocks Reels. Both apps use `WKWebView` with network rules, navigation checks, and page scripts.

## What is here

| Path | What it is |
|---|---|
| `check` | One command that runs all the gates. The gates are `format`, `lint`, `test`, and `build`. Before you tell a user that a change is done, run it. |
| `core/` | The `Core` Swift package. It holds site definitions, route policies, WebKit content rule JSON, page scripts, and unit tests. It uses only `Foundation`. |
| `shell/` | The shared SwiftUI and `WKWebView` layer for both apps. |
| `youtube/` | The `CleanTube` app target entry point and property list. |
| `instagram/` | The `CleanGram` app target entry point and property list. |
| `project.yml` | The XcodeGen project specification for `CleanTube` and `CleanGram`. |
| `Config.xcconfig` | Shared safe defaults for bundle prefix and team ID. |
| `Local.xcconfig.example` | Template for local signing settings. `Local.xcconfig` stays out of Git. |

## What the code must be

- Easy to read. Write code that a junior engineer can read from top to bottom. Use structs, enums, and functions. Do not write macros or complex generic code. If a file is not easy to read, change it until it is easy to read.
- Fast. Keep the `check` script, package tests, and app builds fast.
- Platforms. `Core` tests run on macOS and iOS. Both apps target iOS 17 and newer.
- Zero runtime dependencies. Use standard Swift, `Foundation`, `SwiftUI`, and `WebKit`.
- Safe Swift 6. Do not write unsafe code, force unwraps (`!`), `try!`, or implicitly unwrapped optionals.

## How we build

Build with the procedure that Lauren Tan gives in "All Code Is Slop (Except Mine)" (AI Engineer CODE 2026). Make these layers in this sequence, with the strongest first.

1. The code. Make it not possible to write the error. Give only one procedure for each task. Keep pure logic in `core/` and UIKit or WebKit glue in `shell/`.
2. The compiler, the linter, the formatter, and the tests. Their messages name an alternative.
3. A build of both iOS targets and unit tests for every route rule.
4. A thin layer of prose. Use it only for a decision that the code and the tools cannot make.
5. Persons, last.

If a person corrects you, put the correction in the strongest layer that can hold it. Do not write the correction as an instruction. If the same error occurs two times, add a check for it. Remove previous patterns and workarounds, because agents copy them.

## Hard limits

- Write one comment in each Swift file, and no more. It is one sentence on the first line, and it tells what the file is for. `Package.swift` is the one exception: line 1 keeps `// swift-tools-version: 6.0` and line 2 has the one-sentence comment. When you change a file, make sure that its sentence is still correct.
- Do not add block comments or comments inside embedded JavaScript strings.
- Do not add new markdown files unless a user asks for them.
- Do not use suppressions (`swift-format-ignore`, `swiftlint:disable`) or TODO-style markers (`TODO`, `FIXME`, `HACK`). If a rule is incorrect, change the rule.
- Do not put personal data, team IDs, private bundle identifiers, certificates, or keys in Git.
- Do not make a check less strong to pass a change that fails.
- Do not tell more than the evidence shows.

## How to work

Make each change small. A user must be able to run it and know what it does. For each change, tell the user what changed. Tell how to run it. Tell which checks you did and which problems remain. Tell clearly when a step failed or when you did not do a step.

Before you tell a user that a change is done, examine the diff for readability and run `./check`. Tell an agent that did not write the work to examine it. Give that agent the code and the evidence. Do not give your decision. If a gate fails, do not make the gate less strong.

## How to write

All text is in ASD-STE100 Simplified Technical English. This includes documents, messages, commit messages, and text that you write to users.

- Use a maximum of 20 words in each sentence.
- Write one instruction in each sentence. Put a condition first: "If X, do Y."
- Use only the simple verb forms and the active voice. Use words that end in `-ing` only in technical names. Do not use phrasal verbs.
- Use simple words.
- Do not use semicolons or contractions. Keep the articles. Use a maximum of 6 sentences in each paragraph.
- Do not change a fact to obey a rule. Keep values, paths, commands, and names accurate.

## Personal preferences

- End each message that you write with a last line that has only `—ak`.
- Do not add AI attribution trailers or generated-by footers.
- When you start an agent, set the `model` field. Select the smallest available model that is sufficient.
