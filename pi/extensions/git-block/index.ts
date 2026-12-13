/**
 * Git Gate Extension
 *
 * Intercepts `git push` and `git commit` commands (detected by `gate.ts`,
 * which parses the bash command into an AST using `unbash`), then prompts
 * the user with a 30-second countdown. If the user confirms within 30s, the
 * command runs normally. If they cancel or time out, it's blocked.
 */

import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { isToolCallEventType } from "@earendil-works/pi-coding-agent";
import { describeGitCommand, isBlockedGitCommand } from "./gate.ts";

export default function (pi: ExtensionAPI) {
	pi.on("tool_call", async (event, ctx) => {
		if (!isToolCallEventType("bash", event)) return;

		const command = event.input.command ?? "";
		if (!isBlockedGitCommand(command)) return;

		const controller = new AbortController();
		const timeoutId = setTimeout(() => controller.abort(), 30_000);

		try {
			const summary = describeGitCommand(command);

			const confirmed = await ctx.ui.confirm(
				"Git Gate",
				`Allow? ${summary}`,
				{ signal: controller.signal },
			);

			if (confirmed) {
				// Let it through
				return;
			}

			if (controller.signal.aborted) {
				return {
					block: true,
					reason: `⏱️ Timed out waiting for approval (30s). The git command was blocked. Tell the user and continue with the task — they can run the git command manually if needed.`,
				};
			}

			return {
				block: true,
				reason: `🚫 Git command blocked by user.`,
			};
		} finally {
			clearTimeout(timeoutId);
		}
	});
}
