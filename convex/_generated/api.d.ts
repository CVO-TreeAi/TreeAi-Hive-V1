/* eslint-disable */
/**
 * Generated `api` utility.
 *
 * THIS CODE IS AUTOMATICALLY GENERATED.
 *
 * To regenerate, run `npx convex dev`.
 * @module
 */

import type {
  ApiFromModules,
  FilterApi,
  FunctionReference,
} from "convex/server";
import type * as agents from "../agents.js";
import type * as anthropic from "../anthropic.js";
import type * as auth from "../auth.js";
import type * as collectiveMemory from "../collectiveMemory.js";
import type * as decisions from "../decisions.js";
import type * as monitoring from "../monitoring.js";
import type * as optimization from "../optimization.js";
import type * as recovery from "../recovery.js";
import type * as subscriptions from "../subscriptions.js";
import type * as swarms from "../swarms.js";

/**
 * A utility for referencing Convex functions in your app's API.
 *
 * Usage:
 * ```js
 * const myFunctionReference = api.myModule.myFunction;
 * ```
 */
declare const fullApi: ApiFromModules<{
  agents: typeof agents;
  anthropic: typeof anthropic;
  auth: typeof auth;
  collectiveMemory: typeof collectiveMemory;
  decisions: typeof decisions;
  monitoring: typeof monitoring;
  optimization: typeof optimization;
  recovery: typeof recovery;
  subscriptions: typeof subscriptions;
  swarms: typeof swarms;
}>;
export declare const api: FilterApi<
  typeof fullApi,
  FunctionReference<any, "public">
>;
export declare const internal: FilterApi<
  typeof fullApi,
  FunctionReference<any, "internal">
>;