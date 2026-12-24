import { spawnSync } from "node:child_process";
import { join } from "node:path";
import type { ExtensionAPI } from "@oh-my-pi/pi-coding-agent";

const SHARED = join(import.meta.dirname, "../shared");
export const FILE_TOOLS = new Set(["edit", "write", "ast_edit", "apply_patch"]);
// Some edit modes, the default one included, name their files only inside the edit text.
const EDIT_HEADER = /^(?:@@:open|MV|\*\*\* (?:Add File|Update File|Delete File|Move to):)[ \t]+["']?(.+?)["']?[ \t\r]*$/gm;

function run(script: string, payload: unknown) {
	const result = spawnSync("bash", [join(SHARED, script)], {
		input: JSON.stringify(payload),
		encoding: "utf8",
		timeout: 10_000,
	});
	if (result.status === 0) return undefined;
	if (result.status === 2) return { block: true, reason: result.stderr.trim() };
	const cause = result.error?.message ?? `exit code ${result.status}`;
	return { block: true, reason: `BLOCK: ${script} could not run (${cause}). Reinstall the core plugin.` };
}

export function editedPaths(input: Record<string, unknown>): Set<unknown> {
	const text = typeof input.input === "string" ? input.input : "";
	const headers = [...text.matchAll(EDIT_HEADER)].map(match => match[1]);
	const renames = Array.isArray(input.edits) ? input.edits.map(edit => edit?.rename) : [];
	return new Set([input.path, input.paths, headers, renames].flat());
}

export default function (pi: ExtensionAPI): void {
	pi.on("tool_call", async (event, ctx) => {
		const input: Record<string, unknown> = event.input;
		if (event.toolName === "bash") {
			return run("dirty-merge-protection.sh", {
				tool_input: { command: String(input.command ?? "") },
				cwd: ctx.cwd,
			});
		}
		if (!FILE_TOOLS.has(event.toolName)) return;
		for (const path of editedPaths(input)) {
			if (typeof path !== "string") continue;
			const blocked = run("sensitive-file-protection.sh", { tool_input: { file_path: path } });
			if (blocked) return blocked;
		}
	});
}
