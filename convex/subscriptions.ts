import { query } from "./_generated/server";
import { v } from "convex/values";

// Real-time subscription queries for iOS app integration

// Live hive overview with all key metrics
export const liveHiveOverview = query({
  args: {},
  handler: async (ctx) => {
    const now = Date.now();
    
    // Get all active swarms
    const activeSwarms = await ctx.db
      .query("swarms")
      .withIndex("by_state", (q) => q.eq("state", "active"))
      .collect();

    // Get all active agents
    const activeAgents = await ctx.db
      .query("agents")
      .withIndex("by_status", (q) => q.eq("status", "active"))
      .collect();

    // Get working agents
    const workingAgents = await ctx.db
      .query("agents")
      .withIndex("by_status", (q) => q.eq("status", "working"))
      .collect();

    // Get stale/unhealthy agents
    const staleThreshold = 5 * 60 * 1000; // 5 minutes
    const staleAgents = await ctx.db
      .query("agents")
      .withIndex("by_last_heartbeat")
      .filter((q) => q.lt(q.field("lastHeartbeat"), now - staleThreshold))
      .filter((q) => q.neq(q.field("status"), "terminated"))
      .collect();

    // Get active decisions
    const activeDecisions = await ctx.db
      .query("decisions")
      .withIndex("by_status", (q) => q.eq("status", "voting"))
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
    const allAgents = [...activeAgents, ...workingAgents];
    const avgHealthScore = allAgents.length > 0 
      ? allAgents.reduce((sum, agent) => sum + agent.healthScore, 0) / allAgents.length
      : 0;

    const avgSwarmEfficiency = activeSwarms.length > 0
      ? activeSwarms.reduce((sum, swarm) => sum + swarm.efficiency, 0) / activeSwarms.length
      : 0;

    // Get recent events for activity feed
    const recentEvents = await ctx.db
      .query("events")
      .withIndex("by_timestamp")
      .order("desc")
      .take(20);

    return {
      timestamp: now,
      overview: {
        totalSwarms: activeSwarms.length,
        totalAgents: allAgents.length,
        activeAgents: activeAgents.length,
        workingAgents: workingAgents.length,
        staleAgents: staleAgents.length,
        pendingTasks: pendingTasks.length,
        inProgressTasks: inProgressTasks.length,
        activeDecisions: activeDecisions.length,
        systemHealth: Math.round((avgHealthScore + avgSwarmEfficiency) / 2),
        avgHealthScore: Math.round(avgHealthScore),
        avgSwarmEfficiency: Math.round(avgSwarmEfficiency)
      },
      swarms: activeSwarms.map(swarm => ({
        id: swarm._id,
        name: swarm.name,
        state: swarm.state,
        memberCount: swarm.memberAgents.length,
        efficiency: Math.round(swarm.efficiency),
        priority: swarm.priority,
        topology: swarm.topology
      })),
      agents: allAgents.slice(0, 10).map(agent => ({
        id: agent._id,
        name: agent.name,
        type: agent.type,
        status: agent.status,
        healthScore: agent.healthScore,
        currentTask: agent.currentTask,
        lastHeartbeat: now - agent.lastHeartbeat
      })),
      recentActivity: recentEvents.map(event => ({
        id: event._id,
        type: event.type,
        title: event.title,
        message: event.message,
        severity: event.severity,
        timestamp: event.timestamp,
        source: event.source
      }))
    };
  }
});

// Live agent status for real-time monitoring
export const liveAgentStatus = query({
  args: {
    swarmId: v.optional(v.id("swarms"))
  },
  handler: async (ctx, args) => {
    const now = Date.now();
    
    let agentsQuery = ctx.db.query("agents");
    
    if (args.swarmId) {
      agentsQuery = agentsQuery.withIndex("by_swarm", (q) => q.eq("assignedSwarm", args.swarmId));
    }
    
    const agents = await agentsQuery
      .filter((q) => q.neq(q.field("status"), "terminated"))
      .collect();

    const staleThreshold = 5 * 60 * 1000; // 5 minutes
    const criticalThreshold = 10 * 60 * 1000; // 10 minutes

    return agents.map(agent => {
      const timeSinceHeartbeat = now - agent.lastHeartbeat;
      const isStale = timeSinceHeartbeat > staleThreshold;
      const isCritical = timeSinceHeartbeat > criticalThreshold || agent.healthScore < 30;

      return {
        id: agent._id,
        agentId: agent.agentId,
        name: agent.name,
        type: agent.type,
        role: agent.role,
        status: agent.status,
        healthScore: agent.healthScore,
        currentTask: agent.currentTask,
        assignedSwarm: agent.assignedSwarm,
        capabilities: agent.capabilities,
        lastHeartbeat: agent.lastHeartbeat,
        timeSinceHeartbeat,
        tasksCompleted: agent.tasksCompleted,
        errorCount: agent.errorCount,
        activeConnections: agent.activeConnections,
        cpuUsage: agent.cpuUsage,
        memoryUsage: agent.memoryUsage,
        isStale,
        isCritical,
        alertLevel: isCritical ? "critical" : isStale ? "warning" : "normal"
      };
    });
  }
});

// Live swarm coordination status
export const liveSwarmStatus = query({
  args: {},
  handler: async (ctx) => {
    const swarms = await ctx.db
      .query("swarms")
      .filter((q) => q.neq(q.field("state"), "terminated"))
      .collect();

    const swarmStatusList = await Promise.all(
      swarms.map(async (swarm) => {
        // Get member agents with their current status
        const memberAgents = await Promise.all(
          swarm.memberAgents.map(async (agentId) => {
            const agent = await ctx.db.get(agentId);
            return agent ? {
              id: agent._id,
              name: agent.name,
              type: agent.type,
              status: agent.status,
              healthScore: agent.healthScore,
              currentTask: agent.currentTask
            } : null;
          })
        );

        const activeMembers = memberAgents.filter(agent => 
          agent && agent.status !== "terminated"
        ) as NonNullable<typeof memberAgents[0]>[];

        // Get recent swarm events
        const recentEvents = await ctx.db
          .query("events")
          .withIndex("by_source", (q) => q.eq("source", "swarm").eq("sourceId", swarm._id))
          .order("desc")
          .take(5);

        // Get pending decisions for this swarm
        const pendingDecisions = await ctx.db
          .query("decisions")
          .withIndex("by_swarm", (q) => q.eq("affectedSwarm", swarm._id))
          .filter((q) => q.eq(q.field("status"), "voting"))
          .collect();

        const avgHealthScore = activeMembers.length > 0
          ? activeMembers.reduce((sum, agent) => sum + agent.healthScore, 0) / activeMembers.length
          : 0;

        return {
          id: swarm._id,
          name: swarm.name,
          description: swarm.description,
          state: swarm.state,
          topology: swarm.topology,
          priority: swarm.priority,
          objective: swarm.objective,
          memberCount: swarm.memberAgents.length,
          activeMemberCount: activeMembers.length,
          maxAgents: swarm.maxAgents,
          minAgents: swarm.minAgents,
          coordinatorAgent: swarm.coordinatorAgent,
          efficiency: swarm.efficiency,
          throughput: swarm.throughput,
          responseTime: swarm.responseTime,
          successRate: swarm.successRate,
          avgHealthScore: Math.round(avgHealthScore),
          autoScale: swarm.autoScale,
          consensusThreshold: swarm.consensusThreshold,
          createdAt: swarm.createdAt,
          updatedAt: swarm.updatedAt,
          members: activeMembers,
          recentEvents: recentEvents.map(event => ({
            type: event.type,
            title: event.title,
            message: event.message,
            timestamp: event.timestamp,
            severity: event.severity
          })),
          pendingDecisions: pendingDecisions.length,
          alerts: {
            isUnderCapacity: activeMembers.length < swarm.minAgents,
            isOverCapacity: activeMembers.length > swarm.maxAgents,
            lowEfficiency: swarm.efficiency < 50,
            unhealthyMembers: activeMembers.filter(agent => agent.healthScore < 70).length
          }
        };
      })
    );

    return swarmStatusList;
  }
});

// Live decision and consensus tracking
export const liveDecisionStatus = query({
  args: {
    swarmId: v.optional(v.id("swarms"))
  },
  handler: async (ctx, args) => {
    let decisionsQuery = ctx.db.query("decisions");
    
    if (args.swarmId) {
      decisionsQuery = decisionsQuery.withIndex("by_swarm", (q) => q.eq("affectedSwarm", args.swarmId));
    }

    const activeDecisions = await decisionsQuery
      .filter((q) => q.eq(q.field("status"), "voting"))
      .collect();

    const recentDecisions = await decisionsQuery
      .withIndex("by_proposed_at")
      .order("desc")
      .take(20);

    const decisionsWithDetails = await Promise.all(
      activeDecisions.map(async (decision) => {
        // Get vote details with agent information
        const votes = await Promise.all(
          decision.votes.map(async (vote) => {
            const agent = await ctx.db.get(vote.agentId);
            return {
              agentId: vote.agentId,
              agentName: agent?.name || "Unknown",
              agentType: agent?.type,
              optionId: vote.optionId,
              weight: vote.weight,
              timestamp: vote.timestamp,
              reasoning: vote.reasoning
            };
          })
        );

        // Get eligible voters count
        let eligibleVoters = 0;
        if (decision.affectedSwarm) {
          const swarm = await ctx.db.get(decision.affectedSwarm);
          if (swarm) {
            eligibleVoters = swarm.memberAgents.length;
          }
        } else {
          eligibleVoters = 1; // Just the initiator for non-swarm decisions
        }

        // Calculate vote distribution
        const voteDistribution: Record<string, number> = {};
        decision.options.forEach(option => {
          voteDistribution[option.id] = 0;
        });
        votes.forEach(vote => {
          if (voteDistribution[vote.optionId] !== undefined) {
            voteDistribution[vote.optionId] += vote.weight;
          }
        });

        const timeRemaining = decision.votingDeadline 
          ? Math.max(0, decision.votingDeadline - Date.now())
          : null;

        return {
          id: decision._id,
          title: decision.title,
          description: decision.description,
          type: decision.type,
          status: decision.status,
          options: decision.options,
          votes,
          voteDistribution,
          eligibleVoters,
          votesReceived: votes.length,
          participationRate: Math.round((votes.length / Math.max(1, eligibleVoters)) * 100),
          currentConsensus: Math.round(decision.currentConsensus * 100),
          requiredConsensus: Math.round(decision.requiredConsensus * 100),
          timeRemaining,
          proposedAt: decision.proposedAt,
          votingDeadline: decision.votingDeadline,
          affectedSwarm: decision.affectedSwarm
        };
      })
    );

    return {
      activeDecisions: decisionsWithDetails,
      recentHistory: recentDecisions.slice(0, 10).map(decision => ({
        id: decision._id,
        title: decision.title,
        status: decision.status,
        proposedAt: decision.proposedAt,
        decidedAt: decision.decidedAt,
        implementedAt: decision.implementedAt,
        selectedOption: decision.selectedOption,
        consensus: Math.round(decision.currentConsensus * 100)
      }))
    };
  }
});

// Live collective memory insights
export const liveCollectiveMemory = query({
  args: {
    swarmId: v.optional(v.id("swarms")),
    memoryTypes: v.optional(v.array(v.string())),
    limit: v.optional(v.number())
  },
  handler: async (ctx, args) => {
    const now = Date.now();
    const limit = args.limit || 50;
    
    let memoriesQuery = ctx.db.query("collectiveMemory");

    if (args.swarmId) {
      memoriesQuery = memoriesQuery.withIndex("by_owner_swarm", (q) => q.eq("ownerSwarm", args.swarmId));
    }

    let memories = await memoriesQuery
      .filter((q) => q.or(
        q.eq(q.field("expiresAt"), undefined),
        q.gt(q.field("expiresAt"), now)
      ))
      .order("desc")
      .take(limit);

    // Filter by memory types if specified
    if (args.memoryTypes && args.memoryTypes.length > 0) {
      memories = memories.filter(memory => args.memoryTypes!.includes(memory.memoryType));
    }

    const memoriesWithDetails = await Promise.all(
      memories.map(async (memory) => {
        const ownerAgent = await ctx.db.get(memory.ownerAgent);
        
        return {
          id: memory._id,
          key: memory.key,
          memoryType: memory.memoryType,
          scope: memory.scope,
          content: memory.content.length > 200 ? memory.content.substring(0, 200) + "..." : memory.content,
          fullContent: memory.content,
          metadata: memory.metadata,
          ownerAgent: {
            id: memory.ownerAgent,
            name: ownerAgent?.name || "Unknown",
            type: ownerAgent?.type
          },
          ownerSwarm: memory.ownerSwarm,
          accessLevel: memory.accessLevel,
          createdAt: memory.createdAt,
          updatedAt: memory.updatedAt,
          accessedAt: memory.accessedAt,
          accessCount: memory.accessCount,
          shareCount: memory.shareCount,
          age: now - memory.createdAt,
          lastAccessed: now - memory.accessedAt
        };
      })
    );

    // Calculate memory statistics
    const stats = {
      total: memoriesWithDetails.length,
      byType: {} as Record<string, number>,
      byScope: {} as Record<string, number>,
      byAccessLevel: {} as Record<string, number>,
      avgConfidence: 0,
      avgRelevance: 0,
      totalAccesses: 0,
      totalShares: 0
    };

    memoriesWithDetails.forEach(memory => {
      stats.byType[memory.memoryType] = (stats.byType[memory.memoryType] || 0) + 1;
      stats.byScope[memory.scope] = (stats.byScope[memory.scope] || 0) + 1;
      stats.byAccessLevel[memory.accessLevel] = (stats.byAccessLevel[memory.accessLevel] || 0) + 1;
      stats.avgConfidence += memory.metadata.confidence;
      stats.avgRelevance += memory.metadata.relevance;
      stats.totalAccesses += memory.accessCount;
      stats.totalShares += memory.shareCount;
    });

    if (memoriesWithDetails.length > 0) {
      stats.avgConfidence = Math.round((stats.avgConfidence / memoriesWithDetails.length) * 100);
      stats.avgRelevance = Math.round((stats.avgRelevance / memoriesWithDetails.length) * 100);
    }

    return {
      memories: memoriesWithDetails,
      statistics: stats,
      timestamp: now
    };
  }
});

// Live system performance metrics
export const livePerformanceMetrics = query({
  args: {
    timeWindow: v.optional(v.number()) // minutes
  },
  handler: async (ctx, args) => {
    const now = Date.now();
    const timeWindow = args.timeWindow || 60; // 1 hour default
    const since = now - (timeWindow * 60 * 1000);

    // Get recent metrics
    const metrics = await ctx.db
      .query("metrics")
      .withIndex("by_timestamp")
      .filter((q) => q.gte(q.field("timestamp"), since))
      .collect();

    // Get recent events for error analysis
    const events = await ctx.db
      .query("events")
      .withIndex("by_timestamp")
      .filter((q) => q.gte(q.field("timestamp"), since))
      .collect();

    // Group metrics by type
    const metricsByType = {
      agentPerformance: metrics.filter(m => m.metricType === "agent_performance"),
      swarmEfficiency: metrics.filter(m => m.metricType === "swarm_efficiency"),
      taskCompletion: metrics.filter(m => m.metricType === "task_completion"),
      systemHealth: metrics.filter(m => m.metricType === "system_health"),
      resourceUsage: metrics.filter(m => m.metricType === "resource_usage"),
      communicationLatency: metrics.filter(m => m.metricType === "communication_latency")
    };

    // Calculate performance summaries
    const performanceSummary = {
      agentPerformance: calculateMetricSummary(metricsByType.agentPerformance),
      swarmEfficiency: calculateMetricSummary(metricsByType.swarmEfficiency),
      taskCompletion: calculateMetricSummary(metricsByType.taskCompletion),
      systemHealth: calculateMetricSummary(metricsByType.systemHealth),
      resourceUsage: calculateMetricSummary(metricsByType.resourceUsage),
      communicationLatency: calculateMetricSummary(metricsByType.communicationLatency)
    };

    // Analyze events for system health
    const errorEvents = events.filter(e => e.severity === "error" || e.severity === "critical");
    const warningEvents = events.filter(e => e.severity === "warning");
    
    const alertSummary = {
      totalEvents: events.length,
      errors: errorEvents.length,
      warnings: warningEvents.length,
      errorRate: events.length > 0 ? Math.round((errorEvents.length / events.length) * 100) : 0,
      recentAlerts: [...errorEvents, ...warningEvents]
        .sort((a, b) => b.timestamp - a.timestamp)
        .slice(0, 10)
        .map(event => ({
          id: event._id,
          type: event.type,
          title: event.title,
          message: event.message,
          severity: event.severity,
          timestamp: event.timestamp,
          source: event.source
        }))
    };

    return {
      timestamp: now,
      timeWindow,
      performance: performanceSummary,
      alerts: alertSummary,
      trends: calculateTrends(metricsByType),
      systemStatus: determineSystemStatus(performanceSummary, alertSummary)
    };
  }
});

// Live task and workflow status
export const liveTaskStatus = query({
  args: {
    swarmId: v.optional(v.id("swarms")),
    agentId: v.optional(v.id("agents"))
  },
  handler: async (ctx, args) => {
    let tasksQuery = ctx.db.query("tasks");
    
    if (args.swarmId) {
      tasksQuery = tasksQuery.withIndex("by_assigned_swarm", (q) => q.eq("assignedSwarm", args.swarmId));
    } else if (args.agentId) {
      tasksQuery = tasksQuery.withIndex("by_assigned_to", (q) => q.eq("assignedTo", args.agentId));
    }

    const tasks = await tasksQuery.collect();

    const tasksByStatus = {
      pending: tasks.filter(t => t.status === "pending"),
      assigned: tasks.filter(t => t.status === "assigned"),
      in_progress: tasks.filter(t => t.status === "in_progress"),
      blocked: tasks.filter(t => t.status === "blocked"),
      review: tasks.filter(t => t.status === "review"),
      completed: tasks.filter(t => t.status === "completed"),
      failed: tasks.filter(t => t.status === "failed")
    };

    const tasksWithDetails = await Promise.all(
      [...tasksByStatus.in_progress, ...tasksByStatus.blocked, ...tasksByStatus.review]
        .slice(0, 20)
        .map(async (task) => {
          const assignedAgent = task.assignedTo ? await ctx.db.get(task.assignedTo) : null;
          
          return {
            id: task._id,
            title: task.title,
            description: task.description,
            type: task.type,
            status: task.status,
            priority: task.priority,
            progress: task.progress,
            assignedTo: assignedAgent ? {
              id: task.assignedTo,
              name: assignedAgent.name,
              type: assignedAgent.type
            } : null,
            createdAt: task.createdAt,
            assignedAt: task.assignedAt,
            startedAt: task.startedAt,
            deadline: task.deadline,
            estimatedDuration: task.estimatedDuration,
            actualDuration: task.actualDuration,
            quality: task.quality,
            blockedBy: task.blockedBy,
            dependencies: task.dependencies
          };
        })
    );

    // Calculate task metrics
    const completedTasks = tasksByStatus.completed;
    const avgCompletionTime = completedTasks.length > 0
      ? completedTasks.reduce((sum, task) => {
          return sum + (task.actualDuration || 0);
        }, 0) / completedTasks.length
      : 0;

    const avgQuality = completedTasks.length > 0
      ? completedTasks.reduce((sum, task) => sum + (task.quality || 0), 0) / completedTasks.length
      : 0;

    return {
      summary: {
        total: tasks.length,
        pending: tasksByStatus.pending.length,
        assigned: tasksByStatus.assigned.length,
        inProgress: tasksByStatus.in_progress.length,
        blocked: tasksByStatus.blocked.length,
        review: tasksByStatus.review.length,
        completed: tasksByStatus.completed.length,
        failed: tasksByStatus.failed.length,
        avgCompletionTime: Math.round(avgCompletionTime),
        avgQuality: Math.round(avgQuality),
        successRate: tasks.length > 0 
          ? Math.round((tasksByStatus.completed.length / tasks.length) * 100)
          : 0
      },
      activeTasks: tasksWithDetails,
      blockedTasks: tasksByStatus.blocked.length,
      overdueTasks: tasks.filter(task => 
        task.deadline && task.deadline < Date.now() && task.status !== "completed"
      ).length
    };
  }
});

// Helper functions for performance calculations
function calculateMetricSummary(metrics: any[]) {
  if (metrics.length === 0) {
    return {
      count: 0,
      average: 0,
      min: 0,
      max: 0,
      latest: 0,
      trend: "stable" as const
    };
  }

  const values = metrics.map(m => m.value);
  const average = values.reduce((sum, val) => sum + val, 0) / values.length;
  const latest = values[values.length - 1] || 0;

  // Simple trend calculation
  const midPoint = Math.floor(values.length / 2);
  const firstHalf = values.slice(0, midPoint);
  const secondHalf = values.slice(midPoint);
  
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

  return {
    count: metrics.length,
    average: Math.round(average * 100) / 100,
    min: Math.min(...values),
    max: Math.max(...values),
    latest,
    trend
  };
}

function calculateTrends(metricsByType: any) {
  const trends: Record<string, string> = {};
  
  Object.entries(metricsByType).forEach(([type, metrics]) => {
    const summary = calculateMetricSummary(metrics as any[]);
    trends[type] = summary.trend;
  });

  return trends;
}

function determineSystemStatus(performanceSummary: any, alertSummary: any) {
  // Simple heuristic to determine overall system status
  const errorRate = alertSummary.errorRate;
  const avgPerformance = Object.values(performanceSummary)
    .map((summary: any) => summary.average)
    .reduce((sum: number, val: number) => sum + val, 0) / Object.keys(performanceSummary).length;

  if (errorRate > 10 || avgPerformance < 50) {
    return "critical";
  } else if (errorRate > 5 || avgPerformance < 70) {
    return "warning";
  } else {
    return "healthy";
  }
}