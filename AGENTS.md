# Balloon Squeeze

## Windows storage rule

- Keep all local project work under `E:\game-dev\BalloonSqueeze`. This includes source files, editor downloads, tools, settings, caches, temporary files, logs, and build outputs. The HTML prototype at `E:\game-dev\index.html` is a read-only reference for this project.
- Never use `C:\` for project work. Before running a local development tool, check its working directory and the locations it uses for project data, settings, caches, and temporary files. If a tool requires writing project or development data to `C:\`, use an alternative that can stay on `E:\`, or run that step on GitHub Actions. Leave the step pending if neither route is available.
- Use portable Godot 4 with GDScript. Place the editor in `tools\godot` and create an empty `_sc_` marker next to the executable before first launch so Godot stores editor data beside it. Keep the Godot project in `game\`.
- Run Android builds on GitHub-hosted Linux runners. Keep the Android SDK, NDK, Java tools, Android export templates, and Gradle caches on the runner. If an APK or AAB is downloaded to this computer, save it under the project folder on `E:\`.
- Keep downloaded tools, generated files, local caches, and build outputs out of Git. Store release signing credentials in GitHub Actions secrets and keep them out of source control.
