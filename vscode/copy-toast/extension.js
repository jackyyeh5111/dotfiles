// Runs the copy command named in a keybinding's args, then shows the clipboard
// in a popup that closes itself:
//   { "key": "cmd+y p", "command": "copyToast.run", "args": "copyFilePath" }
const vscode = require("vscode");

const SHOW_MS = 2500;
const MAX_LENGTH = 300;
const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

async function run(command) {
  await vscode.commands.executeCommand(command);
  await sleep(100); // some copy commands return before the clipboard is written
  const text = await vscode.env.clipboard.readText();
  const title = text.length > MAX_LENGTH ? text.slice(0, MAX_LENGTH) + "…" : text;
  // Progress popups are the only kind an extension can close by itself.
  await vscode.window.withProgress(
    { location: vscode.ProgressLocation.Notification, title: `Clipboard: ${title}` },
    () => sleep(SHOW_MS)
  );
}

exports.activate = (context) =>
  context.subscriptions.push(vscode.commands.registerCommand("copyToast.run", run));
