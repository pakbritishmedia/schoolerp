import { describe, expect, it } from "vitest";
import { admissionSchema } from "@/lib/validation/admission";
import { leaveDays, leaveSchema } from "@/lib/validation/leave";
import { changePasswordSchema } from "@/lib/validation/password";
import { validateStudentRows } from "@/lib/validation/student-import";

const validAdmission = {
  fullName: "Ali Raza",
  dateOfBirth: "2015-04-12",
  gender: "Male",
  nationality: "Pakistani",
  bForm: "35202-1234567-1",
  admissionClass: "Class 5",
  admissionDate: "2026-12-08",
  address: "House 1, Street 2",
  city: "Lahore",
  fatherName: "Raza Ahmed",
  motherName: "Ayesha",
  guardianPhone: "0300-1234567",
  parentEmail: "",
  emergencyName: "Raza Ahmed",
  emergencyPhone: "+923001234567",
};

describe("validation", () => {
  it("accepts a complete admission and rejects bad CNIC / phone formats", () => {
    expect(admissionSchema.safeParse(validAdmission).success).toBe(true);
    const bad = admissionSchema.safeParse({ ...validAdmission, bForm: "3520212345671", guardianPhone: "12345" });
    expect(bad.success).toBe(false);
    expect(bad.error?.issues.map((i) => i.path[0]).sort()).toEqual(["bForm", "guardianPhone"]);
  });
  it("rejects a date of birth in the future", () => {
    expect(admissionSchema.safeParse({ ...validAdmission, dateOfBirth: "2999-01-01" }).success).toBe(false);
  });
  it("validates leave ranges and counts days", () => {
    expect(leaveSchema.safeParse({ type: "Sick", from: "2026-12-10", to: "2026-12-09", reason: "Fever and rest" }).success).toBe(false);
    expect(leaveDays("2026-12-10", "2026-12-12")).toBe(3);
    expect(leaveDays("2026-12-10", "2026-12-10", true)).toBe(0.5);
  });
  it("enforces password strength and confirmation", () => {
    expect(changePasswordSchema.safeParse({ current: "x", next: "weak", confirm: "weak" }).success).toBe(false);
    expect(changePasswordSchema.safeParse({ current: "x", next: "StrongPass123", confirm: "StrongPass123" }).success).toBe(true);
  });
  it("flags invalid import rows and duplicate B-Forms within a file", () => {
    const row = { full_name: "Sara", date_of_birth: "2016-01-01", gender: "Female", b_form: "35202-1234567-2", class: "Class 4", admission_date: "2026-04-01", father_name: "Khan", guardian_phone: "03001234567" };
    const res = validateStudentRows([row, { ...row, full_name: "Sara 2" }, { ...row, b_form: "", gender: "X" }]);
    expect(res[0].errors).toEqual([]);
    expect(res[1].errors[0]).toMatch(/Duplicate b_form/);
    expect(res[2].errors.length).toBe(1);
  });
});
