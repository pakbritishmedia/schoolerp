import * as React from "react";
import type { LucideIcon, LucideProps } from "lucide-react";
import { Circle, AlertTriangle, Armchair, ArrowRightLeft, Award, Baby, BadgeDollarSign, BadgePercent, Banknote, BarChart3, Bell, BellRing, BookMarked, BookOpenCheck, BookText, Briefcase, Bus, CalendarCheck, CalendarDays, CalendarHeart, CalendarRange, CheckCircle2, ClipboardCheck, ClipboardList, Clock, DatabaseBackup, FileBadge, FileDown, FileInput, FilePlus2, FileSpreadsheet, Fingerprint, FolderOpen, GraduationCap, History, IdCard, Inbox, KeyRound, Layers, Library, Megaphone, NotebookPen, Package, PenLine, Plane, Play, Plug, Plus, Printer, Receipt, ScanSearch, School, ScrollText, Send, Settings, Sparkles, Store, TrendingUp, Upload, UserCircle, UserCog, UserPlus, UserX, UsersRound, Wallet } from "lucide-react";

const ICONS: Record<string, LucideIcon> = { AlertTriangle, Armchair, ArrowRightLeft, Award, Baby, BadgeDollarSign, BadgePercent, Banknote, BarChart3, Bell, BellRing, BookMarked, BookOpenCheck, BookText, Briefcase, Bus, CalendarCheck, CalendarDays, CalendarHeart, CalendarRange, CheckCircle2, ClipboardCheck, ClipboardList, Clock, DatabaseBackup, FileBadge, FileDown, FileInput, FilePlus2, FileSpreadsheet, Fingerprint, FolderOpen, GraduationCap, History, IdCard, Inbox, KeyRound, Layers, Library, Megaphone, NotebookPen, Package, PenLine, Plane, Play, Plug, Plus, Printer, Receipt, ScanSearch, School, ScrollText, Send, Settings, Sparkles, Store, TrendingUp, Upload, UserCircle, UserCog, UserPlus, UserX, UsersRound, Wallet };

export function getIcon(name: string): LucideIcon {
  return ICONS[name] ?? Circle;
}

/** Renders a Lucide icon by registry name. */
export function DynamicIcon({ name, ...props }: LucideProps & { name: string }) {
  return React.createElement(getIcon(name), props);
}
