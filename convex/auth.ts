import { mutation, query } from "./_generated/server";
import { v } from "convex/values";
import { Doc, Id } from "./_generated/dataModel";

// User authentication and session management
export const createUser = mutation({
  args: {
    userId: v.string(),
    email: v.string(),
    name: v.string(),
    role: v.optional(v.union(
      v.literal("admin"),
      v.literal("operator"),
      v.literal("observer")
    ))
  },
  handler: async (ctx, args) => {
    const now = Date.now();

    // Check if user already exists
    const existingUser = await ctx.db
      .query("users")
      .withIndex("by_user_id", (q) => q.eq("userId", args.userId))
      .first();

    if (existingUser) {
      throw new Error("User already exists");
    }

    // Check if email is already used
    const existingEmail = await ctx.db
      .query("users")
      .withIndex("by_email", (q) => q.eq("email", args.email))
      .first();

    if (existingEmail) {
      throw new Error("Email already in use");
    }

    // Set default permissions based on role
    const defaultPermissions = getDefaultPermissions(args.role || "observer");

    // Create user
    const userId = await ctx.db.insert("users", {
      userId: args.userId,
      email: args.email,
      name: args.name,
      role: args.role || "observer",
      permissions: defaultPermissions,
      allowedSwarms: [],
      lastLoginAt: undefined,
      sessionCount: 0,
      preferences: undefined,
      createdAt: now,
      updatedAt: now,
      isActive: true
    });

    // Log user creation event
    await ctx.db.insert("events", {
      type: "communication",
      source: "system",
      sourceId: "auth_system",
      title: "User Created",
      message: `New user created: ${args.name} (${args.email})`,
      data: JSON.stringify({
        userId: args.userId,
        name: args.name,
        email: args.email,
        role: args.role || "observer"
      }),
      severity: "info",
      targetAgents: [],
      targetSwarms: [],
      broadcast: false,
      processed: true,
      acknowledged: [],
      timestamp: now
    });

    return {
      userId,
      created: true,
      role: args.role || "observer",
      permissions: defaultPermissions
    };
  }
});

export const authenticateUser = mutation({
  args: {
    userId: v.string()
  },
  handler: async (ctx, args) => {
    const now = Date.now();

    const user = await ctx.db
      .query("users")
      .withIndex("by_user_id", (q) => q.eq("userId", args.userId))
      .first();

    if (!user) {
      throw new Error("User not found");
    }

    if (!user.isActive) {
      throw new Error("User account is deactivated");
    }

    // Update login information
    await ctx.db.patch(user._id, {
      lastLoginAt: now,
      sessionCount: user.sessionCount + 1,
      updatedAt: now
    });

    // Log login event
    await ctx.db.insert("events", {
      type: "communication",
      source: "system",
      sourceId: "auth_system",
      title: "User Login",
      message: `User ${user.name} logged in`,
      data: JSON.stringify({
        userId: user.userId,
        name: user.name,
        role: user.role,
        sessionCount: user.sessionCount + 1
      }),
      severity: "info",
      targetAgents: [],
      targetSwarms: [],
      broadcast: false,
      processed: true,
      acknowledged: [],
      timestamp: now
    });

    return {
      authenticated: true,
      user: {
        id: user._id,
        userId: user.userId,
        name: user.name,
        email: user.email,
        role: user.role,
        permissions: user.permissions,
        allowedSwarms: user.allowedSwarms,
        preferences: user.preferences,
        sessionCount: user.sessionCount + 1,
        lastLoginAt: now
      }
    };
  }
});

export const updateUserPermissions = mutation({
  args: {
    targetUserId: v.string(),
    permissions: v.array(v.string()),
    allowedSwarms: v.optional(v.array(v.id("swarms"))),
    updatingUserId: v.string()
  },
  handler: async (ctx, args) => {
    const now = Date.now();

    // Verify updating user has admin permissions
    const updatingUser = await ctx.db
      .query("users")
      .withIndex("by_user_id", (q) => q.eq("userId", args.updatingUserId))
      .first();

    if (!updatingUser || updatingUser.role !== "admin") {
      throw new Error("Insufficient permissions to update user permissions");
    }

    // Find target user
    const targetUser = await ctx.db
      .query("users")
      .withIndex("by_user_id", (q) => q.eq("userId", args.targetUserId))
      .first();

    if (!targetUser) {
      throw new Error("Target user not found");
    }

    // Validate permissions
    const validPermissions = [
      "read_agents",
      "write_agents",
      "read_swarms",
      "write_swarms",
      "read_memory",
      "write_memory",
      "read_decisions",
      "write_decisions",
      "read_tasks",
      "write_tasks",
      "read_metrics",
      "admin_system"
    ];

    const invalidPermissions = args.permissions.filter(perm => 
      !validPermissions.includes(perm)
    );

    if (invalidPermissions.length > 0) {
      throw new Error(`Invalid permissions: ${invalidPermissions.join(", ")}`);
    }

    // Update user permissions
    const updateData: Partial<Doc<"users">> = {
      permissions: args.permissions,
      updatedAt: now
    };

    if (args.allowedSwarms !== undefined) {
      updateData.allowedSwarms = args.allowedSwarms;
    }

    await ctx.db.patch(targetUser._id, updateData);

    // Log permission update
    await ctx.db.insert("events", {
      type: "communication",
      source: "system",
      sourceId: "auth_system",
      title: "User Permissions Updated",
      message: `${updatingUser.name} updated permissions for ${targetUser.name}`,
      data: JSON.stringify({
        targetUserId: args.targetUserId,
        targetUserName: targetUser.name,
        updatingUserId: args.updatingUserId,
        updatingUserName: updatingUser.name,
        newPermissions: args.permissions,
        allowedSwarms: args.allowedSwarms
      }),
      severity: "info",
      targetAgents: [],
      targetSwarms: [],
      broadcast: false,
      processed: true,
      acknowledged: [],
      timestamp: now
    });

    return {
      updated: true,
      targetUser: targetUser.name,
      newPermissions: args.permissions,
      updatedAt: now
    };
  }
});

export const updateUserPreferences = mutation({
  args: {
    userId: v.string(),
    preferences: v.string() // JSON serialized preferences
  },
  handler: async (ctx, args) => {
    const now = Date.now();

    const user = await ctx.db
      .query("users")
      .withIndex("by_user_id", (q) => q.eq("userId", args.userId))
      .first();

    if (!user) {
      throw new Error("User not found");
    }

    // Validate JSON
    try {
      JSON.parse(args.preferences);
    } catch (error) {
      throw new Error("Invalid preferences JSON format");
    }

    await ctx.db.patch(user._id, {
      preferences: args.preferences,
      updatedAt: now
    });

    return {
      updated: true,
      updatedAt: now
    };
  }
});

export const deactivateUser = mutation({
  args: {
    targetUserId: v.string(),
    deactivatingUserId: v.string(),
    reason: v.string()
  },
  handler: async (ctx, args) => {
    const now = Date.now();

    // Verify deactivating user has admin permissions
    const deactivatingUser = await ctx.db
      .query("users")
      .withIndex("by_user_id", (q) => q.eq("userId", args.deactivatingUserId))
      .first();

    if (!deactivatingUser || deactivatingUser.role !== "admin") {
      throw new Error("Insufficient permissions to deactivate user");
    }

    // Find target user
    const targetUser = await ctx.db
      .query("users")
      .withIndex("by_user_id", (q) => q.eq("userId", args.targetUserId))
      .first();

    if (!targetUser) {
      throw new Error("Target user not found");
    }

    // Cannot deactivate other admins
    if (targetUser.role === "admin" && targetUser.userId !== args.deactivatingUserId) {
      throw new Error("Cannot deactivate other admin users");
    }

    await ctx.db.patch(targetUser._id, {
      isActive: false,
      updatedAt: now
    });

    // Log user deactivation
    await ctx.db.insert("events", {
      type: "communication",
      source: "system",
      sourceId: "auth_system",
      title: "User Deactivated",
      message: `${deactivatingUser.name} deactivated user ${targetUser.name}: ${args.reason}`,
      data: JSON.stringify({
        targetUserId: args.targetUserId,
        targetUserName: targetUser.name,
        deactivatingUserId: args.deactivatingUserId,
        deactivatingUserName: deactivatingUser.name,
        reason: args.reason
      }),
      severity: "warning",
      targetAgents: [],
      targetSwarms: [],
      broadcast: false,
      processed: true,
      acknowledged: [],
      timestamp: now
    });

    return {
      deactivated: true,
      targetUser: targetUser.name,
      reason: args.reason,
      deactivatedAt: now
    };
  }
});

// Authorization check functions
export const checkPermission = query({
  args: {
    userId: v.string(),
    permission: v.string(),
    resourceId: v.optional(v.string())
  },
  handler: async (ctx, args) => {
    const user = await ctx.db
      .query("users")
      .withIndex("by_user_id", (q) => q.eq("userId", args.userId))
      .first();

    if (!user || !user.isActive) {
      return { hasPermission: false, reason: "User not found or inactive" };
    }

    // Admin has all permissions
    if (user.role === "admin") {
      return { hasPermission: true, reason: "Admin user" };
    }

    // Check if user has the specific permission
    if (!user.permissions.includes(args.permission)) {
      return { hasPermission: false, reason: "Permission not granted" };
    }

    // Check swarm-specific permissions if resource is a swarm
    if (args.resourceId && args.permission.includes("swarm")) {
      if (user.allowedSwarms.length > 0) {
        const hasSwarmAccess = user.allowedSwarms.some(swarmId => 
          swarmId === args.resourceId
        );
        if (!hasSwarmAccess) {
          return { hasPermission: false, reason: "No access to specified swarm" };
        }
      }
    }

    return { hasPermission: true, reason: "Permission granted" };
  }
});

export const getUserProfile = query({
  args: {
    userId: v.string()
  },
  handler: async (ctx, args) => {
    const user = await ctx.db
      .query("users")
      .withIndex("by_user_id", (q) => q.eq("userId", args.userId))
      .first();

    if (!user) {
      return null;
    }

    // Get allowed swarms with names
    const allowedSwarmsDetails = await Promise.all(
      user.allowedSwarms.map(async (swarmId) => {
        const swarm = await ctx.db.get(swarmId);
        return swarm ? {
          id: swarmId,
          name: swarm.name,
          state: swarm.state
        } : null;
      })
    );

    return {
      id: user._id,
      userId: user.userId,
      name: user.name,
      email: user.email,
      role: user.role,
      permissions: user.permissions,
      allowedSwarms: allowedSwarmsDetails.filter(swarm => swarm !== null),
      lastLoginAt: user.lastLoginAt,
      sessionCount: user.sessionCount,
      preferences: user.preferences ? JSON.parse(user.preferences) : null,
      createdAt: user.createdAt,
      updatedAt: user.updatedAt,
      isActive: user.isActive
    };
  }
});

export const getAllUsers = query({
  args: {
    requestingUserId: v.string()
  },
  handler: async (ctx, args) => {
    // Verify requesting user has admin permissions
    const requestingUser = await ctx.db
      .query("users")
      .withIndex("by_user_id", (q) => q.eq("userId", args.requestingUserId))
      .first();

    if (!requestingUser || requestingUser.role !== "admin") {
      throw new Error("Insufficient permissions to list all users");
    }

    const users = await ctx.db.query("users").collect();

    return await Promise.all(
      users.map(async (user) => {
        // Get allowed swarms with names
        const allowedSwarmsDetails = await Promise.all(
          user.allowedSwarms.map(async (swarmId) => {
            const swarm = await ctx.db.get(swarmId);
            return swarm ? {
              id: swarmId,
              name: swarm.name,
              state: swarm.state
            } : null;
          })
        );

        return {
          id: user._id,
          userId: user.userId,
          name: user.name,
          email: user.email,
          role: user.role,
          permissions: user.permissions,
          allowedSwarms: allowedSwarmsDetails.filter(swarm => swarm !== null),
          lastLoginAt: user.lastLoginAt,
          sessionCount: user.sessionCount,
          createdAt: user.createdAt,
          updatedAt: user.updatedAt,
          isActive: user.isActive
        };
      })
    );
  }
});

// Security audit functions
export const getSecurityAuditLog = query({
  args: {
    requestingUserId: v.string(),
    timeWindow: v.optional(v.number()), // minutes
    eventTypes: v.optional(v.array(v.string())),
    limit: v.optional(v.number())
  },
  handler: async (ctx, args) => {
    // Verify requesting user has admin permissions
    const requestingUser = await ctx.db
      .query("users")
      .withIndex("by_user_id", (q) => q.eq("userId", args.requestingUserId))
      .first();

    if (!requestingUser || requestingUser.role !== "admin") {
      throw new Error("Insufficient permissions to access security audit log");
    }

    const now = Date.now();
    const timeWindow = args.timeWindow || 24 * 60; // 24 hours default
    const since = now - (timeWindow * 60 * 1000);
    const limit = args.limit || 100;

    // Get security-related events
    let events = await ctx.db
      .query("events")
      .withIndex("by_timestamp")
      .filter((q) => q.gte(q.field("timestamp"), since))
      .filter((q) => q.eq(q.field("source"), "system"))
      .filter((q) => q.eq(q.field("sourceId"), "auth_system"))
      .order("desc")
      .take(limit);

    // Filter by event types if specified
    if (args.eventTypes && args.eventTypes.length > 0) {
      events = events.filter(event => 
        args.eventTypes!.some(type => event.message.toLowerCase().includes(type.toLowerCase()))
      );
    }

    return events.map(event => ({
      id: event._id,
      type: event.type,
      title: event.title,
      message: event.message,
      data: event.data ? JSON.parse(event.data) : null,
      severity: event.severity,
      timestamp: event.timestamp,
      processed: event.processed
    }));
  }
});

// Helper function to get default permissions based on role
function getDefaultPermissions(role: string): string[] {
  switch (role) {
    case "admin":
      return [
        "read_agents",
        "write_agents",
        "read_swarms",
        "write_swarms",
        "read_memory",
        "write_memory",
        "read_decisions",
        "write_decisions",
        "read_tasks",
        "write_tasks",
        "read_metrics",
        "admin_system"
      ];
    
    case "operator":
      return [
        "read_agents",
        "write_agents",
        "read_swarms",
        "write_swarms",
        "read_memory",
        "write_memory",
        "read_decisions",
        "write_decisions",
        "read_tasks",
        "write_tasks",
        "read_metrics"
      ];
    
    case "observer":
    default:
      return [
        "read_agents",
        "read_swarms",
        "read_memory",
        "read_decisions",
        "read_tasks",
        "read_metrics"
      ];
  }
}