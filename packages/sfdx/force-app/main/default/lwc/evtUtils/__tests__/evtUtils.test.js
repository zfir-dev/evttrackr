import { reduceError, readQueryParam, isValidEmail } from "c/evtUtils";

describe("c-evt-utils", () => {
  afterEach(() => {
    window.history.replaceState({}, "", "/");
  });

  it("reduces the common error shapes to a message", () => {
    expect(reduceError()).toBe("Unknown error");
    expect(reduceError("plain")).toBe("plain");
    expect(reduceError({ body: { message: "from apex" } })).toBe("from apex");
    expect(reduceError({ body: [{ message: "a" }, { message: "b" }] })).toBe(
      "a, b"
    );
    expect(reduceError(new Error("js error"))).toBe("js error");
    expect(reduceError([{ body: { message: "one" } }, "two"])).toBe("one, two");
    expect(reduceError({ foo: 1 })).toBe("Unknown error");
  });

  it("reads query string parameters", () => {
    window.history.replaceState({}, "", "/register?eventId=a01XX0000000001");
    expect(readQueryParam("eventId")).toBe("a01XX0000000001");
    expect(readQueryParam("missing")).toBeNull();
  });

  it("checks email addresses", () => {
    expect(isValidEmail("sam@example.com")).toBe(true);
    expect(isValidEmail(" sam.sample+events@mail.example.org ")).toBe(true);
    expect(isValidEmail("sam@example")).toBe(false);
    expect(isValidEmail("no-at-sign")).toBe(false);
    expect(isValidEmail(undefined)).toBe(false);
    expect(isValidEmail("x".repeat(250) + "@example.com")).toBe(false);
  });
});
