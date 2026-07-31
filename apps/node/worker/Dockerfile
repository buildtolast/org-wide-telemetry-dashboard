FROM node:20-slim
WORKDIR /app
COPY package.json .
RUN npm install --omit=dev
COPY . .
ENV DD_VERSION=1.1.0
CMD ["node", "index.js"]
