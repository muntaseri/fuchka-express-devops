FROM node:22-alpine
ENV NODE_ENV=production
ENV FUCHKA_DEMO_FAIL_HEALTH=1
WORKDIR /app
COPY package*.json ./
RUN npm ci --omit=dev
COPY server.js ./
USER node
EXPOSE 3000
CMD ["node", "server.js"]
