import { z } from "zod";
import { isoDate, optionalCnic, optionalEmail, pkMobile, requiredText } from "./common";

export const GENDERS = ["Male", "Female"] as const;

export const admissionSchema = z
  .object({
    fullName: requiredText("Student full name"),
    dateOfBirth: isoDate("Date of birth"),
    gender: z.enum(GENDERS, { message: "Select a gender" }),
    nationality: requiredText("Nationality", 60),
    bForm: optionalCnic,
    previousSchool: z.string().trim().max(160).optional().default(""),
    previousClass: z.string().trim().max(60).optional().default(""),
    previousResult: z.string().trim().max(200).optional().default(""),
    admissionClass: requiredText("Admission class", 40),
    preferredSection: z.string().trim().max(10).optional().default(""),
    admissionDate: isoDate("Admission date"),
    address: requiredText("Residential address", 300),
    city: requiredText("City", 60),
    bloodGroup: z.string().trim().max(5).optional().default(""),
    medicalNotes: z.string().trim().max(1000).optional().default(""),
    fatherName: requiredText("Father name"),
    fatherCnic: optionalCnic,
    motherName: requiredText("Mother name"),
    guardianName: z.string().trim().max(120).optional().default(""),
    guardianRelation: z.string().trim().max(40).optional().default(""),
    guardianPhone: pkMobile,
    parentEmail: optionalEmail,
    emergencyName: requiredText("Emergency contact name"),
    emergencyPhone: pkMobile,
  })
  .refine((d) => new Date(d.dateOfBirth) < new Date(), { path: ["dateOfBirth"], message: "Date of birth must be in the past" });

export type AdmissionInput = z.infer<typeof admissionSchema>;
