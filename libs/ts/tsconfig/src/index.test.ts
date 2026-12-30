import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";

function load(name: string): Record<string, unknown> {
  const path = resolve(import.meta.dirname, "..", name);
  return JSON.parse(readFileSync(path, "utf8")) as Record<string, unknown>;
}

describe("@salx/tsconfig", () => {
  it("base 配置启用 strict 与未检查索引访问", () => {
    const base = load("base.json");
    const options = base.compilerOptions as Record<string, unknown>;

    expect(options.strict).toBe(true);
    expect(options.noUncheckedIndexedAccess).toBe(true);
  });

  it("nextjs 配置继承 base 并保留 DOM lib 与 JSX 支持", () => {
    const nextjs = load("nextjs.json");
    const options = nextjs.compilerOptions as Record<string, unknown>;

    expect(nextjs.extends).toBe("./base.json");
    expect(options.lib).toContain("DOM");
    expect(options.jsx).toBe("preserve");
  });
});
