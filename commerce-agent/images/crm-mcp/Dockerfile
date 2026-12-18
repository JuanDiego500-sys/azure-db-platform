# Atomic CRM MCP server (marmelab/atomic-crm-mcp). It has no release tags:
# pin a commit SHA in ATOMIC_CRM_MCP_REF for repeatable builds.
FROM node:24-alpine AS build
ARG ATOMIC_CRM_MCP_REF=main
RUN apk add --no-cache git
WORKDIR /src
RUN git clone https://github.com/marmelab/atomic-crm-mcp.git . && git checkout "${ATOMIC_CRM_MCP_REF}"
RUN npm ci && npm run build && npm prune --omit=dev

FROM node:24-alpine
WORKDIR /app
ENV NODE_ENV=production
COPY --from=build /src/package.json ./
COPY --from=build /src/node_modules ./node_modules
COPY --from=build /src/dist ./dist
USER node
EXPOSE 3000
CMD ["node", "dist/index.js"]
