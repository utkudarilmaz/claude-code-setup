import { spawnSync } from "node:child_process";
import { join } from "node:path";
import type { ExtensionAPI } from "@oh-my-pi/pi-coding-agent";

const SHARED = join(import.meta.dirname, "../shared");

function run(script: string, payload: unknown) {
	const result = spawnSync("bash", [join(SHARED, script)], { input: JSON.stringify(payload), encoding: "utf8" });
	return result.status === 2 ? { block: true, reason: result.stderr.trim() } : undefined;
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
		if (event.toolName !== "edit" && event.toolName !== "write") return;
		const paths: unknown[] = [input.path, ...(Array.isArray(input.paths) ? input.paths : [])];
		for (const path of paths) {
			if (typeof path !== "string") continue;
			const blocked = run("sensitive-file-protection.sh", { tool_input: { file_path: path } });
			if (blocked) return blocked;
		}
	});
}
