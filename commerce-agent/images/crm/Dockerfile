# Atomic CRM frontend with RBK branding.
# Stage 1 builds the static site from the upstream release; stage 2 serves it with nginx.
FROM node:24-alpine AS build
ARG ATOMIC_CRM_REF=v2.0.0
RUN apk add --no-cache git
WORKDIR /src
RUN git clone --depth 1 --branch "${ATOMIC_CRM_REF}" https://github.com/marmelab/atomic-crm.git .
RUN npm ci
# Branding: our App.tsx replaces upstream's (title + logo), plus a color override.
COPY App.tsx rbk-theme.css rbk-logo.svg src/
RUN npm run build

FROM nginx:1.29-alpine
COPY --from=build /src/dist /usr/share/nginx/html
# config.js (Supabase URL + publishable key) is mounted from a ConfigMap at runtime.
