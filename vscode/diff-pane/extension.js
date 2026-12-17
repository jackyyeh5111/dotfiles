// Enlarges the side of the diff named in a keybinding's args, or makes both
// sides even if that side is already enlarged:
//   { "key": "alt+.", "command": "diffPane.toggle", "args": "right" }
//
// VS Code has no command for this. Its diff editor does read a hidden
// splitViewDefaultRatio option from the diffEditor.* settings, and applies it
// to open diffs at once. package.json declares it so it can be written here.
const vscode = require("vscode");

const LEFT_SHARE = { left: 0.85, right: 0.15 };

async function toggle(side) {
  const config = vscode.workspace.getConfiguration("diffEditor");
  const wanted = LEFT_SHARE[side];
  const enlarged = config.get("splitViewDefaultRatio") === wanted;
  // undefined removes the line from settings.json, which means even sides
  await config.update(
    "splitViewDefaultRatio",
    enlarged ? undefined : wanted,
    vscode.ConfigurationTarget.Global
  );
}

exports.activate = (context) =>
  context.subscriptions.push(vscode.commands.registerCommand("diffPane.toggle", toggle));
