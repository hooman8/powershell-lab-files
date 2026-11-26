FROM node:24-alpine

WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev

COPY --chown=node:node server.mjs new-token.mjs ./
RUN mkdir -m 700 /app/.lab && chown node:node /app/.lab

ENV NODE_ENV=production FILE_API_HOST=0.0.0.0
USER node
EXPOSE 8766
CMD ["node", "server.mjs"]
