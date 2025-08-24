import { mutation, query } from "./_generated/server";
import { v } from "convex/values";
import { Doc, Id } from "./_generated/dataModel";

// Agent spawning and lifecycle management
export const spawnAgent = mutation({
  args: {
    name: v.string(),
    type: v.union(
      v.literal("coordinator"),
      v.literal("executor"), 
      v.literal("analyzer"),
      v.literal("messenger"),
      v.literal("specialist")
    ),
    role: v.string(),
    capabilities: v.array(v.string()),
    systemPrompt: v.string(),
    assignedSwarm: v.optional(v.id("swarms")),
    parentAgent: v.optional(v.id("agents")),
    anthropicModelId: v.optional(v.string())
  },
  handler: async (ctx, args) => {
    const now = Date.now();
    const agentId = `agent_${now}_${Math.random().toString(36).substr(2, 9)}`;

    // Create agent record
    const newAgent = await ctx.db.insert("agents", {
      agentId,
      name: args.name,
      type: args.type,
      role: args.role,
      status: "initializing",
      capabilities: args.capabilities,
      assignedSwarm: args.assignedSwarm,
      parentAgent: args.parentAgent,
      childAgents: [],
      lastHeartbeat: now,
      healthScore: 100,
      errorCount: 0,
      tasksCompleted: 0,
      activeConnections: 0,
      anthropicModelId: args.anthropicModelId || "claude-3-5-sonnet-20241022",
      systemPrompt: args.systemPrompt,
      contextWindow: 200000,
      createdAt: now,
      updatedAt: now,
      version: "1.0.0"
    });

    // Update parent agent if specified
    if (args.parentAgent) {
      const parent = await ctx.db.get(args.parentAgent);
      if (parent) {
        await ctx.db.patch(args.parentAgent, {
          childAgents: [...parent.childAgents, newAgent],
          updatedAt: now
        });
      }
    }

    // Log agent creation event
    await ctx.db.insert("events", {
      type: "agent_spawned",
      source: "system",
      sourceId: "agent_manager",
      title: "Agent Spawned",
      message: `Agent ${args.name} (${args.type}) has been spawned`,
      data: JSON.stringify({
        agentId,
        type: args.type,
        role: args.role,
        capabilities: args.capabilities
      }),
      severity: "info",
      targetAgents: [],
      targetSwarms: args.assignedSwarm ? [args.assignedSwarm] : [],
      broadcast: false,
      processed: false,
      acknowledged: [],
      timestamp: now
    });

    return {
      agentId: newAgent,
      internalId: agentId,
      status: "initializing"
    };
  }
});

export const updateAgentStatus = mutation({
  args: {
    agentId: v.id("agents"),
    status: v.union(
      v.literal("initializing"),
      v.literal("active"),
      v.literal("idle"),
      v.literal("working"),
      v.literal("error"),
      v.literal("terminated")
    ),
    currentTask: v.optional(v.string()),
    healthScore: v.optional(v.number()),
    cpuUsage: v.optional(v.number()),
    memoryUsage: v.optional(v.number()),
    errorMessage: v.optional(v.string())
  },
  handler: async (ctx, args) => {
    const now = Date.now();
    const agent = await ctx.db.get(args.agentId);
    
    if (!agent) {
      throw new Error(`Agent ${args.agentId} not found`);
    }

    const updateData: Partial<Doc<"agents">> = {
      status: args.status,
      lastHeartbeat: now,
      updatedAt: now
    };

    if (args.currentTask !== undefined) updateData.currentTask = args.currentTask;
    if (args.healthScore !== undefined) updateData.healthScore = args.healthScore;
    if (args.cpuUsage !== undefined) updateData.cpuUsage = args.cpuUsage;
    if (args.memoryUsage !== undefined) updateData.memoryUsage = args.memoryUsage;

    // Handle error status
    if (args.status === "error") {
      updateData.errorCount = agent.errorCount + 1;
      updateData.healthScore = Math.max(0, (args.healthScore || agent.healthScore) - 10);
      
      // Log error event
      await ctx.db.insert("events", {
        type: "error_occurred",
        source: "agent",
        sourceId: agent.agentId,
        title: "Agent Error",
        message: args.errorMessage || "Agent encountered an error",
        data: JSON.stringify({
          agentId: agent.agentId,
          errorCount: updateData.errorCount,
          healthScore: updateData.healthScore
        }),
        severity: "error",
        targetAgents: [],
        targetSwarms: agent.assignedSwarm ? [agent.assignedSwarm] : [],
        broadcast: false,
        processed: false,
        acknowledged: [],
        timestamp: now
      });
    }

    await ctx.db.patch(args.agentId, updateData);
    
    return {
      success: true,
      updatedAt: now
    };
  }
});

export const sendHeartbeat = mutation({
  args: {
    agentId: v.id("agents"),
    healthScore: v.number(),
    activeConnections: v.number(),
    cpuUsage: v.optional(v.number()),
    memoryUsage: v.optional(v.number()),
    tasksCompleted: v.optional(v.number())
  },
  handler: async (ctx, args) => {
    const now = Date.now();
    const agent = await ctx.db.get(args.agentId);
    
    if (!agent) {
      throw new Error(`Agent ${args.agentId} not found`);
    }

    const updateData: Partial<Doc<"agents">> = {
      lastHeartbeat: now,
      healthScore: args.healthScore,
      activeConnections: args.activeConnections,
      updatedAt: now
    };

    if (args.cpuUsage !== undefined) updateData.cpuUsage = args.cpuUsage;
    if (args.memoryUsage !== undefined) updateData.memoryUsage = args.memoryUsage;
    if (args.tasksCompleted !== undefined) updateData.tasksCompleted = args.tasksCompleted;

    await ctx.db.patch(args.agentId, updateData);

    // Record heartbeat event for monitoring
    await ctx.db.insert("events", {
      type: "heartbeat",
      source: "agent",
      sourceId: agent.agentId,
      title: "Agent Heartbeat",
      message: `Heartbeat from ${agent.name}`,
      data: JSON.stringify({
        healthScore: args.healthScore,
        activeConnections: args.activeConnections,
        cpuUsage: args.cpuUsage,
        memoryUsage: args.memoryUsage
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
      success: true,
      timestamp: now
    };
  }
});

export const terminateAgent = mutation({
  args: {
    agentId: v.id("agents"),
    reason: v.string()
  },
  handler: async (ctx, args) => {
    const now = Date.now();
    const agent = await ctx.db.get(args.agentId);
    
    if (!agent) {
      throw new Error(`Agent ${args.agentId} not found`);
    }

    // Update agent status to terminated
    await ctx.db.patch(args.agentId, {
      status: "terminated",
      updatedAt: now
    });

    // Remove from parent's child list
    if (agent.parentAgent) {
      const parent = await ctx.db.get(agent.parentAgent);
      if (parent) {
        await ctx.db.patch(agent.parentAgent, {
          childAgents: parent.childAgents.filter(id => id !== args.agentId),
          updatedAt: now
        });
      }
    }

    // Terminate child agents
    for (const childId of agent.childAgents) {
      await ctx.db.patch(childId, {
        status: "terminated",
        updatedAt: now
      });
    }

    // Log termination event
    await ctx.db.insert("events", {
      type: "agent_terminated",
      source: "system",
      sourceId: "agent_manager",
      title: "Agent Terminated",
      message: `Agent ${agent.name} has been terminated: ${args.reason}`,
      data: JSON.stringify({
        agentId: agent.agentId,
        reason: args.reason,
        tasksCompleted: agent.tasksCompleted,
        lifespan: now - agent.createdAt
      }),
      severity: "warning",
      targetAgents: [],
      targetSwarms: agent.assignedSwarm ? [agent.assignedSwarm] : [],
      broadcast: false,
      processed: false,
      acknowledged: [],
      timestamp: now
    });

    return {
      success: true,
      terminatedAt: now
    };
  }
});

// Query functions for agent management
export const getAgent = query({
  args: { agentId: v.id("agents") },
  handler: async (ctx, args) => {
    return await ctx.db.get(args.agentId);
  }
});

export const getAgentByInternalId = query({
  args: { agentId: v.string() },
  handler: async (ctx, args) => {
    return await ctx.db
      .query("agents")
      .withIndex("by_agent_id", (q) => q.eq("agentId", args.agentId))
      .first();
  }
});

export const getAgentsByStatus = query({
  args: { 
    status: v.union(
      v.literal("initializing"),
      v.literal("active"),
      v.literal("idle"),
      v.literal("working"),
      v.literal("error"),
      v.literal("terminated")
    )
  },
  handler: async (ctx, args) => {
    return await ctx.db
      .query("agents")
      .withIndex("by_status", (q) => q.eq("status", args.status))
      .collect();
  }
});

export const getAgentsBySwarm = query({
  args: { swarmId: v.id("swarms") },
  handler: async (ctx, args) => {
    return await ctx.db
      .query("agents")
      .withIndex("by_swarm", (q) => q.eq("assignedSwarm", args.swarmId))
      .collect();
  }
});

export const getStaleAgents = query({
  args: { 
    staleTresholdMs: v.optional(v.number()) // Default 5 minutes
  },
  handler: async (ctx, args) => {
    const threshold = args.staleTresholdMs || 5 * 60 * 1000; // 5 minutes
    const cutoff = Date.now() - threshold;
    
    return await ctx.db
      .query("agents")
      .withIndex("by_last_heartbeat")
      .filter((q) => q.lt(q.field("lastHeartbeat"), cutoff))
      .filter((q) => q.neq(q.field("status"), "terminated"))
      .collect();
  }
});

export const getAgentHierarchy = query({
  args: { rootAgentId: v.id("agents") },
  handler: async (ctx, args) => {
    const buildHierarchy = async (agentId: Id<"agents">): Promise<any> => {
      const agent = await ctx.db.get(agentId);
      if (!agent) return null;

      const children = await Promise.all(
        agent.childAgents.map(childId => buildHierarchy(childId))
      );

      return {
        ...agent,
        children: children.filter(child => child !== null)
      };
    };

    return await buildHierarchy(args.rootAgentId);
  }
});

export const getAgentMetrics = query({
  args: { 
    agentId: v.id("agents"),
    timeWindow: v.optional(v.number()) // minutes
  },
  handler: async (ctx, args) => {
    const agent = await ctx.db.get(args.agentId);
    if (!agent) return null;

    const timeWindow = args.timeWindow || 60; // 1 hour default
    const since = Date.now() - (timeWindow * 60 * 1000);

    const metrics = await ctx.db
      .query("metrics")
      .withIndex("by_type_and_entity", (q) => 
        q.eq("metricType", "agent_performance")
         .eq("entityType", "agent")
         .eq("entityId", agent.agentId)
      )
      .filter((q) => q.gte(q.field("timestamp"), since))
      .collect();

    const events = await ctx.db
      .query("events")
      .withIndex("by_source", (q) => 
        q.eq("source", "agent")
         .eq("sourceId", agent.agentId)
      )
      .filter((q) => q.gte(q.field("timestamp"), since))
      .collect();

    return {
      agent,
      metrics,
      events,
      summary: {
        uptime: Date.now() - agent.createdAt,
        lastSeen: Date.now() - agent.lastHeartbeat,
        errorRate: agent.errorCount / Math.max(1, agent.tasksCompleted),
        healthTrend: metrics
          .filter(m => m.metricType === "agent_performance")
          .map(m => m.value)
          .slice(-10) // Last 10 readings
      }
    };
  }
});