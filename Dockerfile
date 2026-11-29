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
# openssl: o motor de schema do Prisma precisa dele para o "db push" na subida.
RUN apt-get update && apt-get install -y --no-install-recommends openssl && rm -rf /var/lib/apt/lists/*
ENV NODE_ENV=production
ENV CHECKPOINT_DISABLE=1
COPY --from=build /opt/central ./
# dados/ (SQLite, .segredo, logs) e o cache do Next apontam para o disco
# persistente: no Vertra o resto do container não é gravável.
RUN rm -rf dados .next/cache && ln -s /app/dados dados && ln -s /app/next-cache .next/cache
EXPOSE 3000
# O cliente do Prisma e o schema já foram gerados no build; na subida só
# aplica as tabelas (idempotente) e inicia.
CMD ["sh", "-c", "mkdir -p /app/dados /app/next-cache && npx prisma db push && exec npx next start -p ${PORT:-3000}"]
