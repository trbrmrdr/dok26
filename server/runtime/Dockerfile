FROM node:20

WORKDIR /app

COPY package*.json ./
RUN npm ci --omit=dev

COPY ./dist ./dist

ENV NODE_ENV=production

EXPOSE 4100

CMD ["node", "./dist/server.js"]
