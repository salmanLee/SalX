import { describe, expect, it } from "vitest";
import config from "./index.js";

describe("@salx/eslint-config", () => {
  it("导出数组形式的 flat config", () => {
    expect(Array.isArray(config)).toBe(true);
    expect(config.length).toBeGreaterThan(0);
  });

  it("第一条配置声明忽略目录", () => {
    const first = config[0];

    expect(first.name).toBe("salx/ignores");
    expect(first.ignores).toContain("**/node_modules/**");
  });

  it("最后一条配置关闭与 Prettier 冲突的规则", () => {
    const last = config[config.length - 1];
    const name = typeof last === "object" && last !== null && "name" in last ? last.name : undefined;

    expect(String(name)).toContain("prettier");
  });
});
