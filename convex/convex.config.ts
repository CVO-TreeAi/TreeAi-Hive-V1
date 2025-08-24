import { defineApp } from "convex/server";

const app = defineApp();
app.use(import("./schema.js"));

export default app;