import type { ExtensionAPI, ExtensionContext } from "@oh-my-pi/pi-coding-agent";
import { truncate, visibleWidth } from "@oh-my-pi/pi-tui/text/width";

const WIDGET = "core-last-prompt";
const ANSWER_LABEL = "# ◆ Final answer";

interface Message {
	role: string;
	content?: unknown;
	synthetic?: boolean;
	attribution?: string;
	customType?: string;
	details?: { name?: string; args?: string; prompt?: string };
}

function promptText(message: Message): string {
	if (message.role === "custom" && message.customType === "skill-prompt" && message.attribution === "user") {
		const { name, args, prompt } = message.details ?? {};
		return prompt ?? (name ? `/skill:${name} ${args ?? ""}` : "");
	}
	if (message.role !== "user" || message.synthetic || message.attribution === "agent") return "";
	if (typeof message.content === "string") return message.content;
	if (!Array.isArray(message.content)) return "";
	return message.content.map(block => (block.type === "text" ? block.text : "")).join(" ");
}

function promptLine(message: Message): string {
	return promptText(message).replace(/[\s\p{Cc}]+/gu, " ").trim();
}

function showPrompt(ctx: ExtensionContext, text: string): void {
	if (!ctx.hasUI) return;
	if (!text) return ctx.ui.setWidget(WIDGET, undefined);
	ctx.ui.setWidget(WIDGET, (_ui, theme) => ({
		render(width: number) {
			const row = truncate(` ❯ ${text}`, Math.max(1, width - 1));
			const fill = " ".repeat(Math.max(0, width - visibleWidth(row)));
			return [theme.bg("userMessageBg", theme.fg("userMessageText", row + fill))];
		},
	}));
}

export default function (pi: ExtensionAPI): void {
	// The renderer cannot use its own message: omp shows it text before a tool call as a finished reply.
	const finalReplies = new Set<number>();

	function readSession(_event: unknown, ctx: ExtensionContext): void {
		let latest = "";
		finalReplies.clear();
		for (const entry of ctx.sessionManager.getBranch()) {
			if (entry.type === "message") {
				const { message } = entry;
				if (message.role === "assistant" && message.stopReason === "stop") finalReplies.add(message.timestamp);
				latest = promptLine(message as Message) || latest;
			} else if (entry.type === "custom_message") {
				latest = promptLine({ ...entry, role: "custom" } as Message) || latest;
			}
		}
		showPrompt(ctx, latest);
	}

	pi.on("session_start", readSession);
	pi.on("session_switch", readSession);
	pi.on("session_branch", readSession);
	pi.on("session_tree", readSession);
	pi.on("message_start", ({ message }, ctx) => {
		const text = promptLine(message as Message);
		if (text) showPrompt(ctx, text);
	});
	pi.on("message_end", ({ message }, ctx) => {
		if (message.role !== "assistant" || message.stopReason !== "stop") return;
		finalReplies.add(message.timestamp);
		if (ctx.hasUI) ctx.ui.rerenderMessage(message.timestamp);
	});

	// omp calls this only when the setting extensionRenderers.assistantText is on.
	pi.registerAssistantTextRenderer(({ message, contentIndex, text, streaming }) => {
		if (streaming || !finalReplies.has(message.timestamp)) return undefined;
		const isFirstText = !message.content.slice(0, contentIndex).some(block => block.type === "text" && block.text.trim());
		return isFirstText ? `${ANSWER_LABEL}\n\n${text}` : undefined;
	});
}
