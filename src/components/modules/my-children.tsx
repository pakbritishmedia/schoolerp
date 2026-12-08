import { Card } from "@/components/ui/card";
import { EmptyState } from "@/components/ui/empty-state";

export function MyChildren() {
  return (
    <Card>
      <EmptyState
        title="No children linked yet"
        description="When the school approves an admission, the child is linked to your account automatically and appears here with attendance, results, homework and fees."
      />
    </Card>
  );
}
