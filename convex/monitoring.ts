import { mutation, query } from "./_generated/server";
import { v } from "convex/values";
import { Doc, Id } from "./_generated/dataModel";

// Live agent status tracking and heartbeat system
export const checkAgentHealth = query({
  args: {},
  handler: async (ctx) => {
    const now = Date.now();
    const staleThreshold = 5 * 60 * 1000; // 5 minutes
    const criticalThreshold = 10 * 60 * 1000; // 10 minutes

    const allAgents = await ctx.db
      .query("agents")
      .filter((q) => q.neq(q.field("status"), "terminated"))
      .collect();

    const healthStatus = {
      healthy: [] as Doc<"agents">[],
      stale: [] as Doc<"agents">[],
      critical: [] as Doc<"agents">[],
      offline: [] as Doc<"agents">[],
      summary: {
        total: allAgents.length,
        healthy: 0,
        stale: 0,
        critical: 0,
        offline: 0,
        avgHealthScore: 0
      }
    };

    let totalHealthScore = 0;

    for (const agent of allAgents) {
      const timeSinceHeartbeat = now - agent.lastHeartbeat;
      totalHealthScore += agent.healthScore;

      if (agent.status === "error" || agent.healthScore < 30) {
        healthStatus.critical.push(agent);
      } else if (timeSinceHeartbeat > criticalThreshold) {
        healthStatus.offline.push(agent);
      } else if (timeSinceHeartbeat > staleThreshold || agent.healthScore < 70) {
        healthStatus.stale.push(agent);
      } else {
        healthStatus.healthy.push(agent);
      }
    }

    healthStatus.summary.healthy = healthStatus.healthy.length;
    healthStatus.summary.stale = healthStatus.stale.length;
    healthStatus.summary.critical = healthStatus.critical.length;
    healthStatus.summary.offline = healthStatus.offline.length;
    healthStatus.summary.avgHealthScore = allAgents.length > 0 
      ? totalHealthScore / allAgents.length 
      : 0;

    return healthStatus;
  }
});

export const getSystemDashboard = query({
  args: {
    timeWindow: v.optional(v.number()) // minutes
  },
  handler: async (ctx, args) => {
    const now = Date.now();
    const timeWindow = args.timeWindow || 60; // 1 hour default
    const since = now - (timeWindow * 60 * 1000);

    // Get active swarms
    const activeSwarms = await ctx.db
      .query("swarms")
      .withIndex("by_state", (q) => q.eq("state", "active"))
      .collect();

    // Get active agents
    const activeAgents = await ctx.db
      .query("agents")
      .withIndex("by_status", (q) => q.eq("status", "active"))
      .collect();

    // Get recent events
    const recentEvents = await ctx.db
      .query("events")
      .withIndex("by_timestamp")
      .filter((q) => q.gte(q.field("timestamp"), since))
      .order("desc")
      .take(100);

    // Get performance metrics
    const performanceMetrics = await ctx.db
      .query("metrics")
      .withIndex("by_timestamp")
      .filter((q) => q.gte(q.field("timestamp"), since))
      .collect();

    // Get pending tasks
    const pendingTasks = await ctx.db
      .query("tasks")
      .withIndex("by_status", (q) => q.eq("status", "pending"))
      .collect();

    const inProgressTasks = await ctx.db
      .query("tasks")
      .withIndex("by_status", (q) => q.eq("status", "in_progress"))
      .collect();

    // Calculate system health metrics
    const systemHealth = calculateSystemHealth(activeAgents, activeSwarms, recentEvents);

    // Get resource usage statistics
    const resourceUsage = calculateResourceUsage(performanceMetrics);

    return {
      timestamp: now,
      overview: {
        activeSwarms: activeSwarms.length,
        activeAgents: activeAgents.length,
        pendingTasks: pendingTasks.length,
        inProgressTasks: inProgressTasks.length,
        systemHealth: systemHealth.overallScore,
        alertCount: recentEvents.filter(e => e.severity === "error" || e.severity === "critical").length
      },
      swarms: activeSwarms.map(swarm => ({
        id: swarm._id,
        name: swarm.name,
        memberCount: swarm.memberAgents.length,
        efficiency: swarm.efficiency,
        state: swarm.state,
        priority: swarm.priority
      })),
      agents: activeAgents.slice(0, 20).map(agent => ({
        id: agent._id,
        name: agent.name,
        type: agent.type,
        healthScore: agent.healthScore,
        status: agent.status,
        lastHeartbeat: now - agent.lastHeartbeat,
        tasksCompleted: agent.tasksCompleted
      })),
      recentEvents: recentEvents.slice(0, 50),
      systemHealth,
      resourceUsage,
      alerts: recentEvents
        .filter(e => e.severity === "error" || e.severity === "critical")
        .slice(0, 10)
    };
  }
});

export const recordPerformanceMetric = mutation({
  args: {
    metricType: v.union(
      v.literal("agent_performance"),
      v.literal("swarm_efficiency"),
      v.literal("task_completion"),
      v.literal("system_health"),
      v.literal("resource_usage"),
      v.literal("communication_latency")
    ),
    entityId: v.string(),
    entityType: v.union(
      v.literal("agent"),
      v.literal("swarm"),
      v.literal("task"),
      v.literal("system")
    ),
    value: v.number(),
    unit: v.string(),
    context: v.optional(v.string()),
    metadata: v.optional(v.string()),
    aggregationType: v.optional(v.union(
      v.literal("instant"),
      v.literal("average"),
      v.literal("sum"),
      v.literal("max"),
      v.literal("min"),
      v.literal("count")
    )),
    timeWindow: v.optional(v.number())
  },
  handler: async (ctx, args) => {
    const now = Date.now();

    const metricId = await ctx.db.insert("metrics", {
      metricType: args.metricType,
      entityId: args.entityId,
      entityType: args.entityType,
      value: args.value,
      unit: args.unit,
      context: args.context,
      metadata: args.metadata,
      aggregationType: args.aggregationType || "instant",
      timeWindow: args.timeWindow,
      timestamp: now,
      collectedAt: now
    });

    return {
      metricId,
      recorded: true,
      timestamp: now
    };
  }
});

export const getAgentStatusStream = query({
  args: {
    agentIds: v.optional(v.array(v.id("agents")))
  },
  handler: async (ctx, args) => {
    const now = Date.now();
    let agents: Doc<"agents">[];

    if (args.agentIds && args.agentIds.length > 0) {
      agents = await Promise.all(
        args.agentIds.map(id => ctx.db.get(id))
      ).then(results => results.filter(agent => agent !== null) as Doc<"agents">[]);
    } else {
      agents = await ctx.db
        .query("agents")
        .filter((q) => q.neq(q.field("status"), "terminated"))
        .collect();
    }

    return agents.map(agent => ({
      id: agent._id,
      agentId: agent.agentId,
      name: agent.name,
      type: agent.type,
      status: agent.status,
      healthScore: agent.healthScore,
      lastHeartbeat: agent.lastHeartbeat,
      timeSinceHeartbeat: now - agent.lastHeartbeat,
      currentTask: agent.currentTask,
      assignedSwarm: agent.assignedSwarm,
      activeConnections: agent.activeConnections,
      cpuUsage: agent.cpuUsage,
      memoryUsage: agent.memoryUsage,
      errorCount: agent.errorCount,
      tasksCompleted: agent.tasksCompleted,
      isStale: (now - agent.lastHeartbeat) > 5 * 60 * 1000, // 5 minutes
      isCritical: agent.healthScore < 30 || (now - agent.lastHeartbeat) > 10 * 60 * 1000
    }));
  }
});

export const getSwarmStatusStream = query({
  args: {
    swarmIds: v.optional(v.array(v.id("swarms")))
  },
  handler: async (ctx, args) => {
    let swarms: Doc<"swarms">[];

    if (args.swarmIds && args.swarmIds.length > 0) {
      swarms = await Promise.all(
        args.swarmIds.map(id => ctx.db.get(id))
      ).then(results => results.filter(swarm => swarm !== null) as Doc<"swarms">[]);
    } else {
      swarms = await ctx.db
        .query("swarms")
        .filter((q) => q.neq(q.field("state"), "terminated"))
        .collect();
    }

    const swarmStatusList = await Promise.all(
      swarms.map(async swarm => {
        // Get member agents
        const memberAgents = await Promise.all(
          swarm.memberAgents.map(agentId => ctx.db.get(agentId))
        );

        const activeMembers = memberAgents.filter(agent => 
          agent && agent.status !== "terminated"
        );

        const avgHealthScore = activeMembers.length > 0
          ? activeMembers.reduce((sum, agent) => sum + (agent?.healthScore || 0), 0) / activeMembers.length
          : 0;

        return {
          id: swarm._id,
          name: swarm.name,
          state: swarm.state,
          topology: swarm.topology,
          priority: swarm.priority,
          memberCount: swarm.memberAgents.length,
          activeMemberCount: activeMembers.length,
          maxAgents: swarm.maxAgents,
          minAgents: swarm.minAgents,
          efficiency: swarm.efficiency,
          throughput: swarm.throughput,
          responseTime: swarm.responseTime,
          successRate: swarm.successRate,
          avgHealthScore,
          coordinatorAgent: swarm.coordinatorAgent,
          autoScale: swarm.autoScale,
          consensusThreshold: swarm.consensusThreshold,
          createdAt: swarm.createdAt,
          updatedAt: swarm.updatedAt,
          isUnderCapacity: activeMembers.length < swarm.minAgents,
          isOverCapacity: activeMembers.length > swarm.maxAgents
        };
      })
    );

    return swarmStatusList;
  }
});

export const cleanupStaleAgents = mutation({
  args: {
    staleThresholdMs: v.optional(v.number()),
    autoRecover: v.optional(v.boolean())
  },
  handler: async (ctx, args) => {
    const now = Date.now();
    const staleThreshold = args.staleThresholdMs || 10 * 60 * 1000; // 10 minutes
    const cutoff = now - staleThreshold;

    const staleAgents = await ctx.db
      .query("agents")
      .withIndex("by_last_heartbeat")
      .filter((q) => q.lt(q.field("lastHeartbeat"), cutoff))
      .filter((q) => q.neq(q.field("status"), "terminated"))
      .collect();

    let recoveredCount = 0;
    let terminatedCount = 0;

    for (const agent of staleAgents) {
      const timeSinceHeartbeat = now - agent.lastHeartbeat;
      
      if (args.autoRecover && timeSinceHeartbeat < 30 * 60 * 1000) { // Less than 30 minutes
        // Try to recover by resetting status
        await ctx.db.patch(agent._id, {
          status: "idle",
          healthScore: Math.max(30, agent.healthScore - 20),
          updatedAt: now
        });
        recoveredCount++;
      } else {
        // Terminate the agent
        await ctx.db.patch(agent._id, {
          status: "terminated",
          updatedAt: now
        });
        terminatedCount++;
      }
    }

    // Log cleanup event
    if (staleAgents.length > 0) {
      await ctx.db.insert("events", {
        type: "system",
        source: "system",
        sourceId: "agent_cleaner",
        title: "Stale Agent Cleanup",
        message: `Processed ${staleAgents.length} stale agents: ${recoveredCount} recovered, ${terminatedCount} terminated`,
        data: JSON.stringify({
          totalProcessed: staleAgents.length,
          recovered: recoveredCount,
          terminated: terminatedCount,
          threshold: staleThreshold
        }),
        severity: "warning",
        targetAgents: [],
        targetSwarms: [],
        broadcast: false,
        processed: true,
        acknowledged: [],
        timestamp: now
      });
    }

    return {
      processed: staleAgents.length,
      recovered: recoveredCount,
      terminated: terminatedCount,
      cleanedAt: now
    };
  }
});

export const getPerformanceReport = query({
  args: {
    entityType: v.optional(v.union(
      v.literal("agent"),
      v.literal("swarm"),
      v.literal("system")
    )),
    timeWindow: v.optional(v.number()), // minutes
    metricTypes: v.optional(v.array(v.string()))
  },
  handler: async (ctx, args) => {
    const now = Date.now();
    const timeWindow = args.timeWindow || 60; // 1 hour default
    const since = now - (timeWindow * 60 * 1000);

    let metricsQuery = ctx.db
      .query("metrics")
      .withIndex("by_timestamp")
      .filter((q) => q.gte(q.field("timestamp"), since));

    if (args.entityType) {
      metricsQuery = metricsQuery.filter((q) => q.eq(q.field("entityType"), args.entityType));
    }

    const metrics = await metricsQuery.collect();

    // Filter by metric types if specified
    const filteredMetrics = args.metricTypes && args.metricTypes.length > 0
      ? metrics.filter(m => args.metricTypes!.includes(m.metricType))
      : metrics;

    // Group metrics by type and entity
    const groupedMetrics: Record<string, Record<string, number[]>> = {};
    
    filteredMetrics.forEach(metric => {
      if (!groupedMetrics[metric.metricType]) {
        groupedMetrics[metric.metricType] = {};
      }
      if (!groupedMetrics[metric.metricType][metric.entityId]) {
        groupedMetrics[metric.metricType][metric.entityId] = [];
      }
      groupedMetrics[metric.metricType][metric.entityId].push(metric.value);
    });

    // Calculate aggregated statistics
    const report = {
      timeWindow: timeWindow,
      period: { start: since, end: now },
      totalMetrics: filteredMetrics.length,
      metricTypes: Object.keys(groupedMetrics),
      aggregated: {} as Record<string, {
        count: number;
        average: number;
        min: number;
        max: number;
        trend: "up" | "down" | "stable";
        entities: string[];
      }>
    };

    // Calculate aggregated statistics for each metric type
    Object.entries(groupedMetrics).forEach(([metricType, entities]) => {
      const allValues = Object.values(entities).flat();
      const average = allValues.reduce((sum, val) => sum + val, 0) / allValues.length;
      
      // Calculate trend (simple comparison of first half vs second half)
      const midPoint = Math.floor(allValues.length / 2);
      const firstHalf = allValues.slice(0, midPoint);
      const secondHalf = allValues.slice(midPoint);
      
      const firstAvg = firstHalf.reduce((sum, val) => sum + val, 0) / Math.max(1, firstHalf.length);
      const secondAvg = secondHalf.reduce((sum, val) => sum + val, 0) / Math.max(1, secondHalf.length);
      
      let trend: "up" | "down" | "stable";
      const percentChange = Math.abs((secondAvg - firstAvg) / Math.max(0.01, firstAvg));
      
      if (percentChange < 0.05) {
        trend = "stable";
      } else if (secondAvg > firstAvg) {
        trend = "up";
      } else {
        trend = "down";
      }

      report.aggregated[metricType] = {
        count: allValues.length,
        average,
        min: Math.min(...allValues),
        max: Math.max(...allValues),
        trend,
        entities: Object.keys(entities)
      };
    });

    return report;
  }
});

// Helper functions
function calculateSystemHealth(
  agents: Doc<"agents">[],
  swarms: Doc<"swarms">[],
  events: Doc<"events">[]
): {
  overallScore: number;
  agentHealth: number;
  swarmHealth: number;
  communicationHealth: number;
  alertLevel: "green" | "yellow" | "red";
} {
  // Agent health score
  const avgAgentHealth = agents.length > 0 
    ? agents.reduce((sum, agent) => sum + agent.healthScore, 0) / agents.length
    : 0;

  // Swarm health score
  const avgSwarmEfficiency = swarms.length > 0
    ? swarms.reduce((sum, swarm) => sum + swarm.efficiency, 0) / swarms.length
    : 0;

  // Communication health (based on error rate)
  const recentErrors = events.filter(e => e.severity === "error" || e.severity === "critical");
  const errorRate = events.length > 0 ? recentErrors.length / events.length : 0;
  const communicationHealth = Math.max(0, 100 - (errorRate * 200)); // Convert to 0-100 scale

  // Overall score
  const overallScore = (avgAgentHealth * 0.4) + (avgSwarmEfficiency * 0.4) + (communicationHealth * 0.2);

  // Alert level
  let alertLevel: "green" | "yellow" | "red";
  if (overallScore >= 80) {
    alertLevel = "green";
  } else if (overallScore >= 60) {
    alertLevel = "yellow";
  } else {
    alertLevel = "red";
  }

  return {
    overallScore,
    agentHealth: avgAgentHealth,
    swarmHealth: avgSwarmEfficiency,
    communicationHealth,
    alertLevel
  };
}

function calculateResourceUsage(metrics: Doc<"metrics">[]): {
  avgCpuUsage: number;
  avgMemoryUsage: number;
  peakCpuUsage: number;
  peakMemoryUsage: number;
  resourceEfficiency: number;
} {
  const cpuMetrics = metrics.filter(m => m.unit === "percentage" && m.context?.includes("cpu"));
  const memoryMetrics = metrics.filter(m => m.unit === "percentage" && m.context?.includes("memory"));

  const avgCpuUsage = cpuMetrics.length > 0
    ? cpuMetrics.reduce((sum, m) => sum + m.value, 0) / cpuMetrics.length
    : 0;

  const avgMemoryUsage = memoryMetrics.length > 0
    ? memoryMetrics.reduce((sum, m) => sum + m.value, 0) / memoryMetrics.length
    : 0;

  const peakCpuUsage = cpuMetrics.length > 0 
    ? Math.max(...cpuMetrics.map(m => m.value))
    : 0;

  const peakMemoryUsage = memoryMetrics.length > 0
    ? Math.max(...memoryMetrics.map(m => m.value))
    : 0;

  // Resource efficiency (inverse of waste)
  const resourceWaste = Math.max(0, (avgCpuUsage + avgMemoryUsage) / 2 - 50); // Optimal around 50%
  const resourceEfficiency = Math.max(0, 100 - resourceWaste);

  return {
    avgCpuUsage,
    avgMemoryUsage,
    peakCpuUsage,
    peakMemoryUsage,
    resourceEfficiency
  };
}