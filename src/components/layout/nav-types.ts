export interface NavItem {
  slug: string;
  label: string;
  icon: string;
}
export interface NavGroup {
  title: string;
  items: NavItem[];
}
