import { mutation, query } from "./_generated/server";
import { v } from "convex/values";
import { Doc, Id } from "./_generated/dataModel";

// Create a new swarm
export const createSwarm = mutation({
  args: {
    name: v.string(),
    description: v.string(),
    topology: v.union(
      v.literal("hierarchical"),
      v.literal("mesh"),
      v.literal("star"),
      v.literal("chain"),
      v.literal("hybrid")
    ),
    objective: v.string(),
    priority: v.union(
      v.literal("low"),
      v.literal("medium"),
      v.literal("high"),
      v.literal("critical")
    ),
    coordinatorAgent: v.id("agents"),
    maxAgents: v.number(),
    minAgents: v.optional(v.number()),
    autoScale: v.optional(v.boolean()),
    consensusThreshold: v.optional(v.number()),
    communicationProtocol: v.optional(v.string())
  },
  handler: async (ctx, args) => {
    const now = Date.now();

    // Verify coordinator agent exists
    const coordinator = await ctx.db.get(args.coordinatorAgent);
    if (!coordinator) {
      throw new Error("Coordinator agent not found");
    }

    // Create swarm
    const swarmId = await ctx.db.insert("swarms", {
      name: args.name,
      description: args.description,
      topology: args.topology,
      state: "initializing",
      objective: args.objective,
      priority: args.priority,
      coordinatorAgent: args.coordinatorAgent,
      memberAgents: [args.coordinatorAgent],
      maxAgents: args.maxAgents,
      minAgents: args.minAgents || 1,
      efficiency: 0,
      throughput: 0,
      responseTime: 0,
      successRate: 0,
      autoScale: args.autoScale || false,
      consensusThreshold: args.consensusThreshold || 0.6,
      communicationProtocol: args.communicationProtocol || "direct",
      createdAt: now,
      updatedAt: now
    });

    // Update coordinator agent's swarm assignment
    await ctx.db.patch(args.coordinatorAgent, {
      assignedSwarm: swarmId,
      updatedAt: now
    });

    // Log swarm creation event
    await ctx.db.insert("events", {
      type: "swarm_created",
      source: "system",
      sourceId: "swarm_manager",
      title: "Swarm Created",
      message: `Swarm '${args.name}' created with ${args.topology} topology`,
      data: JSON.stringify({
        swarmId,
        name: args.name,
        topology: args.topology,
        coordinatorAgentId: coordinator.agentId,
        maxAgents: args.maxAgents,
        priority: args.priority
      }),
      severity: "info",
      targetAgents: [args.coordinatorAgent],
      targetSwarms: [swarmId],
      broadcast: false,
      processed: false,
      acknowledged: [],
      timestamp: now
    });

    return {
      swarmId,
      name: args.name,
      state: "initializing",
      createdAt: now
    };
  }
});

// Add agent to swarm
export const addAgentToSwarm = mutation({
  args: {
    swarmId: v.id("swarms"),
    agentId: v.id("agents")
  },
  handler: async (ctx, args) => {
    const now = Date.now();

    const swarm = await ctx.db.get(args.swarmId);
    if (!swarm) {
      throw new Error("Swarm not found");
    }

    const agent = await ctx.db.get(args.agentId);
    if (!agent) {
      throw new Error("Agent not found");
    }

    // Check if swarm is at capacity
    if (swarm.memberAgents.length >= swarm.maxAgents) {
      throw new Error("Swarm is at maximum capacity");
    }

    // Check if agent is already in swarm
    if (swarm.memberAgents.includes(args.agentId)) {
      throw new Error("Agent is already in this swarm");
    }

    // Add agent to swarm
    await ctx.db.patch(args.swarmId, {
      memberAgents: [...swarm.memberAgents, args.agentId],
      updatedAt: now
    });

    // Update agent's swarm assignment
    await ctx.db.patch(args.agentId, {
      assignedSwarm: args.swarmId,
      updatedAt: now
    });

    // Log agent addition event
    await ctx.db.insert("events", {
      type: "communication",
      source: "swarm",
      sourceId: args.swarmId,
      title: "Agent Added to Swarm",
      message: `Agent ${agent.name} added to swarm ${swarm.name}`,
      data: JSON.stringify({
        agentId: agent.agentId,
        agentName: agent.name,
        swarmName: swarm.name,
        newMemberCount: swarm.memberAgents.length + 1
      }),
      severity: "info",
      targetAgents: swarm.memberAgents,
      targetSwarms: [args.swarmId],
      broadcast: false,
      processed: false,
      acknowledged: [],
      timestamp: now
    });

    // Check if swarm should become active
    if (swarm.state === "initializing" && swarm.memberAgents.length + 1 >= swarm.minAgents) {
      await ctx.db.patch(args.swarmId, {
        state: "active",
        updatedAt: now
      });
    }

    return {
      added: true,
      newMemberCount: swarm.memberAgents.length + 1,
      swarmState: swarm.memberAgents.length + 1 >= swarm.minAgents ? "active" : "initializing"
    };
  }
});

// Remove agent from swarm
export const removeAgentFromSwarm = mutation({
  args: {
    swarmId: v.id("swarms"),
    agentId: v.id("agents"),
    reason: v.optional(v.string())
  },
  handler: async (ctx, args) => {
    const now = Date.now();

    const swarm = await ctx.db.get(args.swarmId);
    if (!swarm) {
      throw new Error("Swarm not found");
    }

    const agent = await ctx.db.get(args.agentId);
    if (!agent) {
      throw new Error("Agent not found");
    }

    // Check if agent is in swarm
    if (!swarm.memberAgents.includes(args.agentId)) {
      throw new Error("Agent is not in this swarm");
    }

    // Cannot remove coordinator unless swarm is being dissolved
    if (swarm.coordinatorAgent === args.agentId && swarm.state !== "terminated") {
      throw new Error("Cannot remove coordinator agent from active swarm");
    }

    // Remove agent from swarm
    const newMemberAgents = swarm.memberAgents.filter(id => id !== args.agentId);
    await ctx.db.patch(args.swarmId, {
      memberAgents: newMemberAgents,
      updatedAt: now
    });

    // Update agent's swarm assignment
    await ctx.db.patch(args.agentId, {
      assignedSwarm: undefined,
      updatedAt: now
    });

    // Log agent removal event
    await ctx.db.insert("events", {
      type: "communication",
      source: "swarm",
      sourceId: args.swarmId,
      title: "Agent Removed from Swarm",
      message: `Agent ${agent.name} removed from swarm ${swarm.name}${args.reason ? `: ${args.reason}` : ''}`,
      data: JSON.stringify({
        agentId: agent.agentId,
        agentName: agent.name,
        swarmName: swarm.name,
        newMemberCount: newMemberAgents.length,
        reason: args.reason
      }),
      severity: "warning",
      targetAgents: newMemberAgents,
      targetSwarms: [args.swarmId],
      broadcast: false,
      processed: false,
      acknowledged: [],
      timestamp: now
    });

    // Check if swarm should scale down or terminate
    if (newMemberAgents.length < swarm.minAgents) {
      await ctx.db.patch(args.swarmId, {
        state: "scaling",
        updatedAt: now
      });
    }

    return {
      removed: true,
      newMemberCount: newMemberAgents.length,
      swarmState: newMemberAgents.length < swarm.minAgents ? "scaling" : swarm.state
    };
  }
});

// Update swarm state
export const updateSwarmState = mutation({
  args: {
    swarmId: v.id("swarms"),
    state: v.union(
      v.literal("initializing"),
      v.literal("active"),
      v.literal("coordinating"),
      v.literal("scaling"),
      v.literal("optimizing"),
      v.literal("error"),
      v.literal("terminated")
    ),
    metrics: v.optional(v.object({
      efficiency: v.optional(v.number()),
      throughput: v.optional(v.number()),
      responseTime: v.optional(v.number()),
      successRate: v.optional(v.number())
    }))
  },
  handler: async (ctx, args) => {
    const now = Date.now();

    const swarm = await ctx.db.get(args.swarmId);
    if (!swarm) {
      throw new Error("Swarm not found");
    }

    const updateData: Partial<Doc<"swarms">> = {
      state: args.state,
      updatedAt: now
    };

    if (args.metrics) {
      if (args.metrics.efficiency !== undefined) updateData.efficiency = args.metrics.efficiency;
      if (args.metrics.throughput !== undefined) updateData.throughput = args.metrics.throughput;
      if (args.metrics.responseTime !== undefined) updateData.responseTime = args.metrics.responseTime;
      if (args.metrics.successRate !== undefined) updateData.successRate = args.metrics.successRate;
    }

    // Handle terminated state
    if (args.state === "terminated") {
      updateData.completedAt = now;
    }

    await ctx.db.patch(args.swarmId, updateData);

    // Log state change event
    await ctx.db.insert("events", {
      type: args.state === "terminated" ? "swarm_dissolved" : "communication",
      source: "swarm",
      sourceId: args.swarmId,
      title: "Swarm State Changed",
      message: `Swarm ${swarm.name} state changed to ${args.state}`,
      data: JSON.stringify({
        swarmName: swarm.name,
        previousState: swarm.state,
        newState: args.state,
        metrics: args.metrics,
        memberCount: swarm.memberAgents.length
      }),
      severity: args.state === "error" ? "error" : "info",
      targetAgents: swarm.memberAgents,
      targetSwarms: [args.swarmId],
      broadcast: false,
      processed: false,
      acknowledged: [],
      timestamp: now
    });

    // Record metrics if provided
    if (args.metrics) {
      for (const [metricName, value] of Object.entries(args.metrics)) {
        if (value !== undefined) {
          await ctx.db.insert("metrics", {
            metricType: "swarm_efficiency",
            entityId: args.swarmId,
            entityType: "swarm",
            value: value,
            unit: getMetricUnit(metricName),
            context: `Swarm ${swarm.name} ${metricName}`,
            aggregationType: "instant",
            timestamp: now,
            collectedAt: now
          });
        }
      }
    }

    return {
      updated: true,
      newState: args.state,
      updatedAt: now
    };
  }
});

// Dissolve swarm
export const dissolveSwarm = mutation({
  args: {
    swarmId: v.id("swarms"),
    reason: v.string()
  },
  handler: async (ctx, args) => {
    const now = Date.now();

    const swarm = await ctx.db.get(args.swarmId);
    if (!swarm) {
      throw new Error("Swarm not found");
    }

    // Update swarm state to terminated
    await ctx.db.patch(args.swarmId, {
      state: "terminated",
      completedAt: now,
      updatedAt: now
    });

    // Remove swarm assignment from all member agents
    for (const agentId of swarm.memberAgents) {
      await ctx.db.patch(agentId, {
        assignedSwarm: undefined,
        updatedAt: now
      });
    }

    // Log swarm dissolution event
    await ctx.db.insert("events", {
      type: "swarm_dissolved",
      source: "system",
      sourceId: "swarm_manager",
      title: "Swarm Dissolved",
      message: `Swarm '${swarm.name}' dissolved: ${args.reason}`,
      data: JSON.stringify({
        swarmId: args.swarmId,
        swarmName: swarm.name,
        reason: args.reason,
        memberCount: swarm.memberAgents.length,
        lifespan: now - swarm.createdAt,
        finalEfficiency: swarm.efficiency,
        finalThroughput: swarm.throughput
      }),
      severity: "warning",
      targetAgents: swarm.memberAgents,
      targetSwarms: [],
      broadcast: false,
      processed: false,
      acknowledged: [],
      timestamp: now
    });

    return {
      dissolved: true,
      dissolvedAt: now,
      lifespan: now - swarm.createdAt
    };
  }
});

// Auto-scale swarm based on performance
export const autoScaleSwarm = mutation({
  args: {
    swarmId: v.id("swarms")
  },
  handler: async (ctx, args) => {
    const now = Date.now();

    const swarm = await ctx.db.get(args.swarmId);
    if (!swarm || !swarm.autoScale) {
      return { scaled: false, reason: "Auto-scaling not enabled" };
    }

    // Get recent performance metrics
    const recentMetrics = await ctx.db
      .query("metrics")
      .withIndex("by_type_and_entity", (q) => 
        q.eq("metricType", "swarm_efficiency")
         .eq("entityType", "swarm")
         .eq("entityId", args.swarmId)
      )
      .filter((q) => q.gte(q.field("timestamp"), now - 10 * 60 * 1000)) // Last 10 minutes
      .collect();

    if (recentMetrics.length < 5) {
      return { scaled: false, reason: "Insufficient metrics data" };
    }

    const avgEfficiency = recentMetrics.reduce((sum, m) => sum + m.value, 0) / recentMetrics.length;
    const currentLoad = swarm.memberAgents.length;

    let scaleAction: "up" | "down" | "none" = "none";
    let targetAgents = currentLoad;

    // Scale up if efficiency is low and we're below max capacity
    if (avgEfficiency < 0.6 && currentLoad < swarm.maxAgents) {
      scaleAction = "up";
      targetAgents = Math.min(swarm.maxAgents, currentLoad + 1);
    }
    // Scale down if efficiency is high and we're above min capacity
    else if (avgEfficiency > 0.9 && currentLoad > swarm.minAgents) {
      scaleAction = "down";
      targetAgents = Math.max(swarm.minAgents, currentLoad - 1);
    }

    if (scaleAction === "none") {
      return { scaled: false, reason: "No scaling needed" };
    }

    // Update swarm state to scaling
    await ctx.db.patch(args.swarmId, {
      state: "scaling",
      updatedAt: now
    });

    // Log scaling event
    await ctx.db.insert("events", {
      type: "communication",
      source: "swarm",
      sourceId: args.swarmId,
      title: "Auto-scaling Triggered",
      message: `Swarm ${swarm.name} scaling ${scaleAction} from ${currentLoad} to ${targetAgents} agents`,
      data: JSON.stringify({
        swarmName: swarm.name,
        scaleAction,
        currentAgents: currentLoad,
        targetAgents,
        avgEfficiency,
        trigger: "performance_metrics"
      }),
      severity: "info",
      targetAgents: swarm.memberAgents,
      targetSwarms: [args.swarmId],
      broadcast: false,
      processed: false,
      acknowledged: [],
      timestamp: now
    });

    return {
      scaled: true,
      action: scaleAction,
      currentAgents: currentLoad,
      targetAgents,
      avgEfficiency,
      updatedAt: now
    };
  }
});

// Query functions for swarm management
export const getSwarm = query({
  args: { swarmId: v.id("swarms") },
  handler: async (ctx, args) => {
    return await ctx.db.get(args.swarmId);
  }
});

export const getSwarmsByState = query({
  args: { 
    state: v.union(
      v.literal("initializing"),
      v.literal("active"),
      v.literal("coordinating"),
      v.literal("scaling"),
      v.literal("optimizing"),
      v.literal("error"),
      v.literal("terminated")
    )
  },
  handler: async (ctx, args) => {
    return await ctx.db
      .query("swarms")
      .withIndex("by_state", (q) => q.eq("state", args.state))
      .collect();
  }
});

export const getSwarmWithAgents = query({
  args: { swarmId: v.id("swarms") },
  handler: async (ctx, args) => {
    const swarm = await ctx.db.get(args.swarmId);
    if (!swarm) return null;

    const agents = await Promise.all(
      swarm.memberAgents.map(agentId => ctx.db.get(agentId))
    );

    return {
      ...swarm,
      agents: agents.filter(agent => agent !== null)
    };
  }
});

export const getActiveSwarms = query({
  args: {},
  handler: async (ctx) => {
    return await ctx.db
      .query("swarms")
      .withIndex("by_state", (q) => q.eq("state", "active"))
      .collect();
  }
});

export const getSwarmMetrics = query({
  args: {
    swarmId: v.id("swarms"),
    timeWindow: v.optional(v.number()) // minutes
  },
  handler: async (ctx, args) => {
    const swarm = await ctx.db.get(args.swarmId);
    if (!swarm) return null;

    const timeWindow = args.timeWindow || 60; // 1 hour default
    const since = Date.now() - (timeWindow * 60 * 1000);

    const metrics = await ctx.db
      .query("metrics")
      .withIndex("by_type_and_entity", (q) => 
        q.eq("metricType", "swarm_efficiency")
         .eq("entityType", "swarm")
         .eq("entityId", args.swarmId)
      )
      .filter((q) => q.gte(q.field("timestamp"), since))
      .collect();

    const events = await ctx.db
      .query("events")
      .withIndex("by_source", (q) => 
        q.eq("source", "swarm")
         .eq("sourceId", args.swarmId)
      )
      .filter((q) => q.gte(q.field("timestamp"), since))
      .collect();

    const agents = await Promise.all(
      swarm.memberAgents.map(agentId => ctx.db.get(agentId))
    );

    return {
      swarm,
      metrics,
      events,
      agents: agents.filter(agent => agent !== null),
      summary: {
        lifespan: Date.now() - swarm.createdAt,
        memberCount: swarm.memberAgents.length,
        avgHealthScore: agents.reduce((sum, agent) => 
          sum + (agent?.healthScore || 0), 0
        ) / Math.max(1, agents.length),
        recentStateChanges: events
          .filter(e => e.type === "communication" && e.title.includes("State Changed"))
          .length
      }
    };
  }
});

export const getSwarmTopology = query({
  args: { swarmId: v.id("swarms") },
  handler: async (ctx, args) => {
    const swarm = await ctx.db.get(args.swarmId);
    if (!swarm) return null;

    const agents = await Promise.all(
      swarm.memberAgents.map(async (agentId) => {
        const agent = await ctx.db.get(agentId);
        if (!agent) return null;

        // Get agent connections based on recent communication
        const recentEvents = await ctx.db
          .query("events")
          .withIndex("by_source", (q) => 
            q.eq("source", "agent")
             .eq("sourceId", agent.agentId)
          )
          .filter((q) => q.gte(q.field("timestamp"), Date.now() - 30 * 60 * 1000)) // Last 30 minutes
          .collect();

        return {
          ...agent,
          connections: recentEvents
            .filter(e => e.type === "communication")
            .map(e => e.targetAgents)
            .flat()
            .filter((targetId, index, arr) => arr.indexOf(targetId) === index) // unique
        };
      })
    );

    return {
      swarm,
      topology: {
        type: swarm.topology,
        nodes: agents.filter(agent => agent !== null),
        coordinator: swarm.coordinatorAgent,
        connections: buildConnectionMap(agents.filter(agent => agent !== null), swarm.topology)
      }
    };
  }
});

// Helper functions
function getMetricUnit(metricName: string): string {
  const units: Record<string, string> = {
    efficiency: "percentage",
    throughput: "tasks/hour",
    responseTime: "milliseconds",
    successRate: "percentage"
  };
  return units[metricName] || "count";
}

function buildConnectionMap(agents: any[], topology: string): Array<{from: string, to: string, weight: number}> {
  const connections: Array<{from: string, to: string, weight: number}> = [];
  
  switch (topology) {
    case "hierarchical":
      // Coordinator connects to all, agents don't connect to each other
      agents.forEach(agent => {
        if (agent.connections) {
          agent.connections.forEach((targetId: Id<"agents">) => {
            connections.push({
              from: agent.agentId,
              to: targetId,
              weight: 1.0
            });
          });
        }
      });
      break;
      
    case "mesh":
      // Every agent can connect to every other agent
      agents.forEach(agent => {
        if (agent.connections) {
          agent.connections.forEach((targetId: Id<"agents">) => {
            connections.push({
              from: agent.agentId,
              to: targetId,
              weight: 0.8
            });
          });
        }
      });
      break;
      
    case "star":
      // All agents connect through coordinator
      const coordinator = agents.find(a => a.type === "coordinator");
      if (coordinator) {
        agents
          .filter(a => a.agentId !== coordinator.agentId)
          .forEach(agent => {
            connections.push({
              from: agent.agentId,
              to: coordinator.agentId,
              weight: 1.0
            });
            connections.push({
              from: coordinator.agentId,
              to: agent.agentId,
              weight: 1.0
            });
          });
      }
      break;
      
    default:
      // Direct connections based on recent communication
      agents.forEach(agent => {
        if (agent.connections) {
          agent.connections.forEach((targetId: Id<"agents">) => {
            connections.push({
              from: agent.agentId,
              to: targetId,
              weight: 0.5
            });
          });
        }
      });
  }
  
  return connections;
}