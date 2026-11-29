# Sistema (Next.js). Rastro e WhatsApp têm os próprios Dockerfiles em servicos/.
# O código fica fora de /app: no Vertra Cloud /app é o disco persistente,
# montado por cima do que a imagem tiver ali.
FROM node:22-bookworm-slim AS base
WORKDIR /opt/central
RUN apt-get update && apt-get install -y --no-install-recommends python3 make g++ && rm -rf /var/lib/apt/lists/*

FROM base AS build
COPY package.json package-lock.json ./
COPY prisma ./prisma
COPY prisma.config.ts ./
COPY scripts ./scripts
RUN npm ci
COPY . .
ARG DATABASE_URL=file:./dados/central.db
ENV DATABASE_URL=$DATABASE_URL
RUN npm run build

FROM node:22-bookworm-slim
WORKDIR /opt/central
ENV NODE_ENV=production
COPY --from=build /opt/central ./
# dados/ (SQLite, .segredo, logs) aponta para o disco persistente.
RUN rm -rf dados && ln -s /app/dados dados
EXPOSE 3000
# Aplica as tabelas (idempotente) e sobe.
CMD ["sh", "-c", "mkdir -p /app/dados && node scripts/db.mjs && exec npx next start -p ${PORT:-3000}"]
