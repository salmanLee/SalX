import { describe, expect, it } from "vitest";
import eslintConfigPrettier from "eslint-config-prettier";
import config from "./index.js";

describe("@salx/eslint-config", () => {
  it("导出数组形式的 flat config", () => {
    expect(Array.isArray(config)).toBe(true);
    expect(config.length).toBeGreaterThan(0);
  });

  it("第一条配置声明忽略目录", () => {
    const first = config[0];

    expect(first).toBeDefined();
    expect(first?.name).toBe("salx/ignores");
    expect(first?.ignores).toContain("**/node_modules/**");
  });

  it("末尾包含 eslint-config-prettier 以关闭与 Prettier 冲突的规则", () => {
    expect(config).toContain(eslintConfigPrettier);
  });
});
