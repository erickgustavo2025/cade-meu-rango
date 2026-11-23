import { UserRole } from "@prisma/client";

export interface AuthorizedUser {
  id: string;
  enrollment: string;
  email: string | null;
  name: string;
  role: UserRole;
  classroomId: string | null;
  classroom: {
    id: string;
    name: string;
    code: string;
    color: string | null;
    logoUrl: string | null;
  } | null;
}
