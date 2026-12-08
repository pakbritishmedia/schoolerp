import { round2 } from "./grading";

export interface VoucherLine {
  head: string;
  amount: number;
}

export interface VoucherInput {
  lines: VoucherLine[];
  arrears: number;
  discountPercent?: number; // applied to tuition-type lines only
  discountableHeads?: string[];
  fixedDiscount?: number;
  lateFine?: number;
}

export interface VoucherTotals {
  gross: number;
  discount: number;
  arrears: number;
  lateFine: number;
  payable: number;
}

export function computeVoucher(v: VoucherInput): VoucherTotals {
  const gross = round2(v.lines.reduce((s, l) => s + l.amount, 0));
  const discountBase = v.discountableHeads ? v.lines.filter((l) => v.discountableHeads!.includes(l.head)).reduce((s, l) => s + l.amount, 0) : gross;
  const discount = round2(Math.min(gross, (discountBase * (v.discountPercent ?? 0)) / 100 + (v.fixedDiscount ?? 0)));
  const lateFine = round2(v.lateFine ?? 0);
  const payable = round2(Math.max(0, gross - discount + v.arrears + lateFine));
  return { gross, discount, arrears: round2(v.arrears), lateFine, payable };
}

/** Late fine: fixed per day after due date, capped. Dates are school-local YYYY-MM-DD strings. */
export function lateFine(dueDate: string, paidOn: string, perDay: number, cap: number): number {
  const days = Math.floor((Date.parse(paidOn) - Date.parse(dueDate)) / 86_400_000);
  return days > 0 ? Math.min(cap, days * perDay) : 0;
}
