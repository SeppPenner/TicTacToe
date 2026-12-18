# Project rules for Claude

## What this is

TicTacToe is a Windows Forms application that plays the standard Tic Tac Toe game. As it ships, a
human plays against a computer opponent that picks its move with a min max search over a game tree.
The UI is localized in German and English through the NuGet package
[HaemmerElectronics.SeppPenner.Language](https://www.nuget.org/packages/HaemmerElectronics.SeppPenner.Language/),
the language files live next to the executable. The game logic is mainly taken from
[Wisam Y Acteen](http://www.wisamyacteen.com/2012/11/an-artificial-intelligence-example-tic-tac-toe-using-c/),
which the `Readme.md` credits. The repository is an application, it is **not** published as a NuGet
package: no `GeneratePackageOnBuild`, no push script. It ships as an Inno Setup installer that is
tracked in this repository.

One solution `src/TicTacToe.sln` with exactly one project:

- `src/TicTacToe/TicTacToe.csproj`, `OutputType` `WinExe`, `UseWindowsForms`, the whole
  application. There is no test project, no `.github` folder and no pipeline file.

Layout inside `src/TicTacToe`:

- `Program.cs`: the entry point. It creates the form, adds a `HumanPlayer` ("Joe", `Pieces.X`) and a
  `ComputerPlayer` ("HAL", `Pieces.O`) and runs the form.
- `Main.cs` plus `Main.Designer.cs` and `Main.resx`: the form class `TicTacToeForm`. It drives the
  game, draws the grid and the pieces onto `ticTacToePanel`, translates a double click into a board
  position, polls the players for their moves on a background thread and fills the language combo
  box. The designer file holds the panel, the menu strip with `Game` / `New Game` (F2), the language
  label and the language combo box.
- `TicTacToeGame.cs`: turn handling on top of a `Board`, plus the move stack.
- `Board.cs`: the 3x3 board as `int[,]`, the winner and draw detection and `Clone` for the search.
- `Player.cs`, `HumanPlayer.cs`, `ComputerPlayer.cs`: the player hierarchy. `Player` is abstract and
  raises `PlayerMoved`, the human waits for a double click, the computer searches a move.
- `Node.cs`, `MaximumNode.cs`, `MinimumNode.cs`, `EvaluationFunction.cs`: the min max search.
  `Node` expands and sorts children and hands its evaluation function down the tree, the two
  subclasses differ in sort order and in whose perspective they evaluate.
- `Pieces.cs`, `Players.cs`, `TicTacToeMove.cs`, `OpponentPieceHelper.cs`,
  `InvalidMoveException.cs`: the small supporting types.
- `PlayerMovedArgs.cs`, `PlayerMovedHandler.cs`, `SquareDoubleClickHandler.cs`,
  `TicTacToeBoardClickedEventArgs.cs`: the event plumbing between form and players.
- `GlobalUsings.cs`: all usings of the project.
- `languages/de-DE.xml` and `languages/en-US.xml`: the UI texts, 13 keys each, copied to the output
  directory with `CopyToOutputDirectory=Always`. `License.txt` and `Tic Tac Toe.ico` are copied the
  same way.

Repository root: `Readme.md` (the only user documentation), `Changelog.md`, `License.txt` (MIT), two
screenshots (`Screenshot.PNG`, `Screenshot_2.PNG`), `.gitattributes`, `.gitignore` and the `Setup`
folder with `TicTacToe-Setup.iss`, `build-setup-files.bat` and `publish-release.ps1`. The built
installer is not tracked, it is a release asset. There is no `Updating.md` and no `HowToUse.md`.

## Build

```powershell
dotnet build src/TicTacToe.sln -c Release
```

- Single target framework `net11.0-windows`, no multi-targeting. `RuntimeIdentifiers` is `win-x64`.
- All build properties live directly in `src/TicTacToe/TicTacToe.csproj`. There is **no**
  `Directory.Build.props` in this repository.
- `TreatWarningsAsErrors` is enabled, so every warning breaks the build, NuGet warnings (`NU****`)
  from restore included. A clean build reports zero warnings, keep it that way.
- `NU1803` (HTTP source usage during restore) is the one warning suppressed via `NoWarn`. Fix
  warnings instead of extending that list. `NuGetAudit` and `NuGetAuditMode=all` are on, so a
  vulnerable transitive package fails the build too.
- Versions come from GitVersion.MsBuild out of the git tags, for example `1.0.8-1` for the first
  commit after tag `1.0.7`. Never edit a version property or an assembly version by hand.
- Restore needs nuget.org. If a private feed is configured globally on the machine and answers 404
  for public packages, restore fails with `NU1301`. Then build with an explicit source:
  `dotnet build src/TicTacToe.sln -c Release --source https://api.nuget.org/v3/index.json`.
- **There are no tests.** `dotnet test` has nothing to run. A behaviour change is verified by
  starting the application and playing, or by driving the affected classes from a throwaway console
  project outside this repository that references `TicTacToe.csproj`. `Board`, `TicTacToeGame` and
  `ComputerPlayer` are usable that way, they only need an `ILanguage`, and an empty
  `Languages.Implementation.Language` is enough as long as no exception message is needed. Never
  claim a run happened without running it.
- Anything about clicking has to be checked in a **Release** build, the two polling loops behave
  differently once the JIT optimizes them (see the quirks). Injected mouse input only arrives when
  the window really is in the foreground, and `SetForegroundWindow` from another process usually
  fails, `SwitchToThisWindow` or a click on the title bar works.

## Code conventions

Follow the surrounding code, it is consistent throughout every file:

- File header comment block with `<copyright file="..." company="Hämmer Electronics">` and a
  `<summary>`, then the file-scoped namespace. The `ä` is a real umlaut, the files are UTF-8. Watch
  out when a tool rewrites a file, three headers had lost the umlaut to a replacement character
  until version 1.0.8.0.
- XML doc comments on every type and every member, private members included, no exceptions.
  Members that override or implement something additionally carry `<inheritdoc cref="..."/>` and
  `<seealso cref="..."/>` pointing at the base type.
- `Nullable`, `ImplicitUsings` and `LangVersion latest` are enabled.
- New `using` directives go into `GlobalUsings.cs`, inside the existing `#pragma warning disable
  IDE0065` block, never at the top of a file. The editorconfig requires usings inside the namespace
  (`csharp_using_directive_placement=inside_namespace:warning`), which global usings cannot satisfy,
  that is what the pragma is for. Do not add other pragmas. The comment text in that block is
  German because Visual Studio generated it, leave it alone.
- Fields, properties, methods and events are always accessed with `this.` qualification
  (`dotnet_style_qualification_for_*` at severity `warning`).
- `src/.editorconfig` also enforces braces everywhere, no multiple blank lines, four spaces, CRLF,
  UTF-8, file scoped namespaces, `System` usings sorted first and `IDE0005` as warning. Analyzer
  warnings are fixed, not silenced.
- `Main.Designer.cs` is generated by the Windows Forms designer and does not follow these rules.
  Change the layout in the designer, not by hand.

## Known quirks

Do not silently "clean up" these, they are existing behaviour:

- **The players are hardcoded.** `Program.Main` always builds a human `X` against a computer `O`
  with the default search depth. The commented out alternatives in that method (a one move
  lookahead, a five move lookahead) are kept as documentation of what `ComputerPlayer` can do.
  There is no UI to change any of it.
- **The search depth is 2.** `ComputerPlayer.DefaultSearchDepth` is a private constant. The
  computer therefore sees its own move and the answer to it, which is enough to block and to take a
  win, but it does not play a perfect game. Raising the number makes it stronger and slower.
- **The first move is random.** When `ComputerPlayer` moves on an empty board it picks a random open
  position instead of searching, so the games differ from each other.
- **The evaluation function has to be handed down the tree.** `Node` copies `EvaluatorLocal` from
  its parent in the constructor, only the root gets one assigned from outside through the
  `Evaluator` property. Without that copy every child evaluates to the `?? -1` fallback in
  `Evaluate`, all nodes end up with the same value and the computer just takes the first open
  square. That was the state up to version 1.0.7.0, do not remove the line.
- **Two polling loops across three threads, and both fields have to stay `volatile`.**
  `HumanPlayer.Move` waits for `alreadyMoved`, which the UI thread sets, and
  `TicTacToeForm.GetMoveForPlayer` waits for `lastMove`, which the player thread sets. Both fields
  are `volatile` and both loops call `Thread.Sleep`. Drop either and the optimized build hangs on
  the first move: the JIT hoists the field read out of the loop, the waiting thread never sees the
  write and two cores spin at 100 percent. The build up to version 1.0.7.0 had exactly that, it
  worked in Debug and the shipped installer did not react to a click. `GetMoveForPlayer` also
  subscribes to `PlayerMoved` before it starts the player thread, a computer player is finished
  before the next statement would run.
- **The threads are not stopped, they are dropped.** `mainThread` and `playerThread` are only ever
  set to `null`, which ends no thread, and `MainFormClosed` calls `Environment.Exit(0)` to get rid
  of them. Replacing the polling loops with wait handles is a threading rewrite, not a cleanup.
- **`HasWinner` has a side effect.** It also sets `WinningPiece`, and `IsDraw`, `IsGameOver` and
  `EvaluationFunction.Evaluate` all call it. Making it side effect free means finding every caller
  that relies on `WinningPiece` being current.
- **Rows and columns are interchangeable, but only because both are 3.** `Board.GetPoint` divides by
  `NumberOfColumns` and takes the modulo of `NumberOfRows`, and `EvaluateColumns` loops over
  `Board.Columns` in both directions. On a non square board all of that breaks.
- **Dead statements that the compiler accepts.** `Board.IsWinnerDiagonallyToRightDown` opens with a
  `GetPoint(position);` whose result is dropped, the setter of `Node.MyPiece` calls
  `OpponentPieceHelper.GetOpponentPiece(value)` and drops the result, and
  `EvaluationFunction.FunctionCalls` counts calls that nobody reads. None of it produces a warning,
  so none of it breaks the build.
- **`GetWord` returns null for an unknown key** and does not fall back to another language. That is
  why `Board` and `TicTacToeGame` write `?? string.Empty` around the message of an
  `InvalidMoveException`. Both language files carry the same 13 keys, a new key goes into both.
- **The startup language is selected by name, not by index.** `InitializeLanguageManager` sets
  `DefaultLanguageIdentifier` (`de-DE`) and `LoadLanguagesToCombo` then looks up that language's name
  in the combo box instead of setting `SelectedIndex = 0`. The fixed index up to version 1.0.8.0 tied
  the startup language to the order of `GetLanguages()` and silently threw away the language that had
  just been set, so a third language file that happens to load first would change the startup
  language of the program. `InitializeLanguageManager` also subscribes to `OnLanguageChanged` before
  it sets the language, otherwise the first change is missed and `this.language` stays null until
  something else raises the event.
- **The window title is not localized.** `LoadTitleAndDescription` sets
  `Application.ProductName + " " + Application.ProductVersion`, so the title shows the full
  GitVersion information version including branch and commit sha, for example
  `TicTacToe 1.0.8-1+Branch.master.Sha....`. On a tagged commit it is just `TicTacToe 1.0.8`.
- **`Pieces.Empty` is not a valid argument** for `OpponentPieceHelper.GetOpponentPiece`, it throws
  `NotImplementedException`. Only pass a piece that is actually on the board.
- **`Board.MakeMove` throws `InvalidMoveException` without a message** while the other throw sites
  pass a localized text. Adding a message there means adding a language key to both files.
- **AppVeyor badge without CI in the repository.** `Readme.md` links an AppVeyor build that is
  configured outside of this repository.
- **The installer is not in the repository.** It is attached to the GitHub release of its tag by
  `Setup/publish-release.ps1`. `.gitignore` excludes `*.exe`, so a built installer stays untracked on
  its own, never add it with `git add -f` again. Up to version 1.0.8.0 every release committed one,
  which is why the history carries eleven of them, ten framework dependent ones around 1.6 MB and
  the self contained 1.0.8.0 one at 35 MB. Those stay in the history, only new releases no longer
  add to it.
- **`Setup/TicTacToe-Setup.iss` is UTF-8 with a BOM.** Inno Setup 6 only reads a script as UTF-8
  when a BOM is there, otherwise it falls back to the system code page. Without the BOM the
  publisher `Hämmer Electronics` turns into `HÃ¤mmer Electronics` in the installer on any machine
  whose code page is not Windows-1252. Keep the BOM, keep CRLF.
- **`src/TicTacToe.sln.DotSettings`** is tracked and holds nothing but a ReSharper user dictionary.
  Leave it alone.
- **`.gitattributes` sets `* text=auto`** and every rule of the Visual Studio template below it is
  commented out. Any binary file that git must not normalize needs its own rule.

## Releasing

1. Make the change.
2. Add an entry at the top of `Changelog.md` in the existing format:
   `* **Version 1.0.8.0 (2026-08-18)** : Short description.`
3. Set `MyAppVersion` in `Setup/TicTacToe-Setup.iss` to the same four part version. The file is
   UTF-8 with a BOM and CRLF, keep both.
4. Commit that.
5. Tag the commit with the plain version number, no `v` prefix (`1.0.7`, `1.0.6`, ...). The existing
   tags are lightweight tags, create new ones the same way.
6. Push the commits and the tag.
7. Build the installer, **after** the tag, otherwise GitVersion burns a prerelease version into the
   shipped executable. Run `Setup/build-setup-files.bat` from the `Setup` folder (it deletes `bin`
   and `obj` below `src`, publishes self contained for `win-x64` and removes the `*.pdb` files),
   then compile `Setup/TicTacToe-Setup.iss` with `ISCC.exe`.
8. Attach the installer to the release of that tag:
   `powershell -File Setup/publish-release.ps1 -Tag 1.0.9`. The installer is **not** committed.

The version in the `Changelog.md` has four parts (`1.0.9.0`), the tag has three (`1.0.9`).
GitVersion turns the tag into the assembly version, so an untagged commit produces something like
`1.0.9-1+Branch.master.Sha...`. There is no package to push, so the release ends with the uploaded
asset.

`publish-release.ps1` talks to the GitHub REST API directly because the `gh` CLI is not installed on
this machine. It takes the token from the same credential store that `git push` uses
(`git credential fill`), so no token is written into a file, a config or a commit. The token needs
the `repo` scope, which the stored one has. The script creates the release if it does not exist,
replaces an asset of the same name and refuses to run when the tag has not been pushed yet. It works
in Windows PowerShell 5.1 and in PowerShell 7, but it needs a **normal console**: in an environment
whose standard input is redirected to the null device, `git credential fill` fails with
`refusing to work with credential missing protocol field` and no token comes back.

## Git

- **Never amend a commit.** No `git commit --amend`, not for a typo in the message, not to add a
  forgotten file, not even when the commit is still local. Write a follow-up commit instead. The
  release versions come from tags on exact commits, an amended commit leaves its tag pointing at a
  commit that no longer exists in the branch.

## Writing style

- Commit messages are written **in English only**: short, precise subject line, explanatory body
  when needed.
- Code comments and comments in project files such as `.csproj` are **always English**, regardless
  of the language used in the conversation.
- **No em dashes or en dashes** (`—`, `–`), neither in prose, commit messages, code comments nor
  documentation. Use a regular hyphen, comma, colon, parentheses or a separate sentence.
- German texts (documentation, chat replies, UI texts in the language files) always use real umlauts
  and ß, never ASCII transliterations such as `ae`, `oe`, `ue` or `ss`. Identifiers, file names and
  configuration keys stay unchanged where umlauts are technically undesirable.
