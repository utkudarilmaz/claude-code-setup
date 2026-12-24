import { execFile } from "node:child_process";
import { existsSync, realpathSync } from "node:fs";
import { homedir } from "node:os";
import { basename, resolve, sep } from "node:path";
import { promisify } from "node:util";
import type { ExtensionAPI, ExtensionContext } from "@oh-my-pi/pi-coding-agent";
import { editedPaths, FILE_TOOLS } from "./core-hooks.ts";

const STATUS = "core-worktree";
const HEREDOC = /(?<!<)<<-?[ \t]*(["']?)(\w+)\1(.*)\n[^]*?^\t*\2$/gm;
// Quoted text and comments match first, so that a `cd` in a commit message or a search is not followed.
const SHELL_TOKEN =
	/\\[^]|"(?:\\[^]|[^"\\])*"|'[^']*'|(?<!\S)#.*|([()])|(?:\b(cd)|\b(?:git|make)\s+-C)\s+("[^"]+"|'[^']+'|[^\s;&|()]+)/g;
const URL = /^[a-z][a-z0-9+.-]*:\/\//i;
const git = promisify(execFile);

function commandDirectories(command: string, cwd: string): string[] {
	const directories: string[] = [];
	const outer: string[] = [];
	let base = cwd;
	for (const [, paren, cd, quoted] of command.replace(HEREDOC, "$3").matchAll(SHELL_TOKEN)) {
		// A `cd` in a subshell ends with it.
		if (paren === "(") outer.push(base);
		else if (paren === ")") base = outer.pop() ?? base;
		if (!quoted) continue;
		const target = quoted.replace(/^(["'])(.*)\1$/, "$2").replace(/^~(?=\/|$)/, homedir());
		// Only the shell knows the value of a variable or `cd -`, and later paths may depend on it.
		if (/^-|[$`]/.test(target)) break;
		const directory = resolve(base, target);
		directories.push(directory);
		if (cd) base = directory;
	}
	return directories;
}

async function listWorktrees(cwd: string): Promise<string[]> {
	try {
		const { stdout } = await git("git", ["-C", cwd, "worktree", "list", "--porcelain"], { timeout: 5_000 });
		const paths = [...stdout.matchAll(/^worktree (.+)$/gm)].map(match => match[1]);
		// A worktree can be inside another one, so the longest match has to come first.
		return paths.filter(path => existsSync(path)).sort((a, b) => b.length - a.length);
	} catch {
		return [];
	}
}

function worktreeOf(path: string, worktrees: string[]): string | undefined {
	if (!existsSync(path)) return undefined;
	const real = realpathSync(path);
	return worktrees.find(worktree => real === worktree || real.startsWith(worktree + sep));
}

export default function (pi: ExtensionAPI): void {
	let current: string | undefined;

	function show(ctx: ExtensionContext, worktree: string | undefined): void {
		current = worktree;
		ctx.ui.setStatus(STATUS, worktree && `${ctx.ui.theme.symbols.symbol("icon.worktree")} ${basename(worktree)}`);
	}

	pi.on("session_switch", (_event, ctx) => {
		if (ctx.hasUI) show(ctx, undefined);
	});

	pi.on("tool_result", async (event, ctx) => {
		if (!ctx.hasUI || ctx.agent.kind !== "main") return;
		const input: Record<string, unknown> = event.input;
		let paths: string[] = [];
		if (event.toolName === "bash") {
			paths = commandDirectories(String(input.command ?? ""), ctx.cwd);
		} else if (FILE_TOOLS.has(event.toolName) && !event.isError) {
			paths = [...editedPaths(input)]
				.filter((path): path is string => typeof path === "string" && !URL.test(path))
				.map(path => resolve(ctx.cwd, path));
		}
		if (paths.length === 0 && !current) return;

		const worktrees = await listWorktrees(ctx.cwd);
		const used = paths.map(path => worktreeOf(path, worktrees)).findLast(worktree => worktree !== undefined);
		const next = used ?? (current && worktrees.includes(current) ? current : undefined);
		// The path and git items already show the worktree that the session itself is in.
		show(ctx, next === worktreeOf(ctx.cwd, worktrees) ? undefined : next);
	});
}
