export const SESSION_INCLUDE = {
  releases: {
    include: {
      classroom: {
        select: {
          id: true,
          name: true,
          code: true,
          color: true,
          logoUrl: true,
        },
      },
    },
    orderBy: { effectivePosition: "asc" as const },
  },
} as const;
