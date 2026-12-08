import { describe, expect, it } from "vitest";
import { computeVoucher, lateFine } from "@/lib/fees";

describe("fee vouchers", () => {
  it("applies percentage discount to tuition only, then adds arrears and fine", () => {
    const t = computeVoucher({
      lines: [
        { head: "Tuition", amount: 8000 },
        { head: "Transport", amount: 3000 },
      ],
      discountPercent: 25,
      discountableHeads: ["Tuition"],
      arrears: 1500,
      lateFine: 200,
    });
    expect(t).toEqual({ gross: 11000, discount: 2000, arrears: 1500, lateFine: 200, payable: 10700 });
  });
  it("never produces a negative payable", () => {
    expect(computeVoucher({ lines: [{ head: "Tuition", amount: 1000 }], arrears: 0, fixedDiscount: 5000 }).payable).toBe(0);
  });
  it("charges late fine per day after due date, capped", () => {
    expect(lateFine("2026-12-10", "2026-12-10", 50, 500)).toBe(0);
    expect(lateFine("2026-12-10", "2026-12-13", 50, 500)).toBe(150);
    expect(lateFine("2026-12-10", "2027-01-30", 50, 500)).toBe(500);
  });
});
