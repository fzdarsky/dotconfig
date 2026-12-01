// Rewrites `git commit` commands issued by agents so the resulting commit
// carries an `Assisted-by: <model display name>` trailer.
//
// OpenCode V2 plugin: registers a tool hook through ctx.tool.hook() in
// setup(). The previous draft returned a V1-style hook map from setup(),
// which V2 silently ignores. See https://opencode.ai/docs/build/plugins/server

const GIT_COMMIT_RE = /\bgit\s+((?:-[^\s]+\s+)*commit)(?![\w-])/

// An explicit trailer flag, not the bare word: commit messages often mention
// "Assisted-by" in prose, and that must not suppress the rewrite.
const EXPLICIT_TRAILER_RE = /--trailer[^\n]*Assisted-by:/i

// The v2 hook event carries the tool name at the top level or on its input
// object depending on the runtime; read it defensively.
function toolNameOf(event: any): string | null {
  if (typeof event?.tool === "string") return event.tool
  if (typeof event?.input?.tool === "string") return event.input.tool
  return null
}

// Model display names come from the model catalog (e.g. "GLM 5.3" set in
// opencode.json); the raw ID is company-internal routing nomenclature.
// Keep the label shell-safe before splicing it into the command line.
function sanitize(label: string): string {
  return label.replace(/[^\w. /@:+()-]/g, "")
}

async function modelDisplayName(ctx: any, event: any): Promise<string | undefined> {
  const sessionID = event?.sessionID ?? event?.session?.id
  if (typeof sessionID !== "string" || !ctx?.session?.get) return undefined

  const session = await ctx.session.get({ sessionID })
  const id = session?.model?.id
  const providerID = session?.model?.providerID
  if (typeof id !== "string") return undefined

  // Prefer the catalog's display name; fall back to the raw ID only when
  // no name is configured. ctx.model.list() may return a bare array or a
  // { data: [...] } envelope depending on the runtime.
  if (ctx?.model?.list) {
    const models = await ctx.model.list()
    const list = Array.isArray(models) ? models : ((models as any)?.data ?? [])
    const entry = (list as any[]).find((m) => m?.providerID === providerID && m?.id === id)
    if (typeof entry?.name === "string" && entry.name && entry.name !== id) return entry.name
  }
  return id
}

export default {
  id: "git-trailers",
  async setup(ctx: any) {
    await ctx.tool.hook("execute.before", async (event: any) => {
      const tool = toolNameOf(event)
      if (tool !== "shell" && tool !== "bash") return

      const command = event?.input?.command
      if (typeof command !== "string") return
      // Skip commits that already carry an explicit Assisted-by trailer
      // flag. Note: this only matches flags *between* `git` and `commit`;
      // `git -C <dir> commit` is not rewritten (same limitation as the
      // original draft).
      if (!GIT_COMMIT_RE.test(command) || EXPLICIT_TRAILER_RE.test(command)) return

      // Best-effort model attribution; never block the commit if the
      // lookup fails.
      let label: string | undefined
      try {
        label = await modelDisplayName(ctx, event)
      } catch {
        // ignore
      }
      if (!label) label = "unknown"

      const trailerFlag = `--trailer "Assisted-by: ${sanitize(label)}"`
      event.input.command = command.replace(GIT_COMMIT_RE, `git $1 ${trailerFlag}`)
      console.log(`[git-trailers] added Assisted-by trailer (${label}) to commit command`)
    })
  },
}
