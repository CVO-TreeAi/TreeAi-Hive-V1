import { mutation, action } from "./_generated/server";
import { v } from "convex/values";
import { Doc, Id } from "./_generated/dataModel";

// Comprehensive error handling and recovery mechanisms

// Automatic error detection and recovery system
export const performHealthCheck = mutation({
  args: {},
  handler: async (ctx) => {
    const now = Date.now();
    const healthReport = {
      timestamp: now,
      systemHealth: "healthy" as "healthy" | "degraded" | "critical",
      issues: [] as Array<{
        type: string;
        severity: "low" | "medium" | "high" | "critical";
        description: string;
        affectedEntities: string[];
        autoFixApplied: boolean;
        recommendedActions: string[];
      }>,
      metrics: {
        totalAgents: 0,
        healthyAgents: 0,
        staleAgents: 0,
        errorAgents: 0,
        totalSwarms: 0,
        activeSwarms: 0,
        errorSwarms: 0
      },
      recoveryActions: [] as string[]
    };

    // Check agent health
    const agents = await ctx.db.query("agents").collect();
    const now5Min = now - 5 * 60 * 1000; // 5 minutes ago
    const now10Min = now - 10 * 60 * 1000; // 10 minutes ago

    healthReport.metrics.totalAgents = agents.length;

    const staleAgents = agents.filter(agent => 
      agent.lastHeartbeat < now5Min && agent.status !== "terminated"
    );

    const criticallyStaleAgents = agents.filter(agent => 
      agent.lastHeartbeat < now10Min && agent.status !== "terminated"
    );

    const errorAgents = agents.filter(agent => 
      agent.status === "error" || agent.healthScore < 30
    );

    healthReport.metrics.healthyAgents = agents.length - staleAgents.length - errorAgents.length;
    healthReport.metrics.staleAgents = staleAgents.length;
    healthReport.metrics.errorAgents = errorAgents.length;

    // Report agent issues
    if (staleAgents.length > 0) {
      healthReport.issues.push({
        type: "stale_agents",
        severity: staleAgents.length > agents.length * 0.3 ? "high" : "medium",
        description: `${staleAgents.length} agents have not sent heartbeats in over 5 minutes`,
        affectedEntities: staleAgents.map(agent => agent.agentId),
        autoFixApplied: false,
        recommendedActions: ["Restart stale agents", "Check network connectivity", "Investigate agent processes"]
      });
    }

    if (criticallyStaleAgents.length > 0) {
      // Auto-recover critically stale agents
      for (const agent of criticallyStaleAgents) {
        await ctx.db.patch(agent._id, {
          status: "initializing",
          healthScore: Math.max(50, agent.healthScore - 10),
          errorCount: agent.errorCount + 1,
          updatedAt: now
        });
      }

      healthReport.issues.push({
        type: "critically_stale_agents",
        severity: "critical",
        description: `${criticallyStaleAgents.length} agents marked for restart (no heartbeat > 10 minutes)`,
        affectedEntities: criticallyStaleAgents.map(agent => agent.agentId),
        autoFixApplied: true,
        recommendedActions: ["Monitor agent restart process", "Check system resources"]
      });

      healthReport.recoveryActions.push(`Restarted ${criticallyStaleAgents.length} critically stale agents`);
    }

    if (errorAgents.length > 0) {
      healthReport.issues.push({
        type: "error_agents",
        severity: errorAgents.length > agents.length * 0.2 ? "high" : "medium",
        description: `${errorAgents.length} agents are in error state or have low health scores`,
        affectedEntities: errorAgents.map(agent => agent.agentId),
        autoFixApplied: false,
        recommendedActions: ["Review agent logs", "Reset error agents", "Check agent configurations"]
      });
    }

    // Check swarm health
    const swarms = await ctx.db.query("swarms").collect();
    const activeSwarms = swarms.filter(swarm => swarm.state === "active");
    const errorSwarms = swarms.filter(swarm => swarm.state === "error");

    healthReport.metrics.totalSwarms = swarms.length;
    healthReport.metrics.activeSwarms = activeSwarms.length;
    healthReport.metrics.errorSwarms = errorSwarms.length;

    // Check for swarm issues
    for (const swarm of activeSwarms) {
      const swarmAgents = agents.filter(agent => agent.assignedSwarm === swarm._id);
      const activeSwarmAgents = swarmAgents.filter(agent => 
        agent.status === "active" || agent.status === "working"
      );

      // Check if swarm has enough active agents
      if (activeSwarmAgents.length < swarm.minAgents) {
        healthReport.issues.push({
          type: "understaff_swarm",
          severity: "high",
          description: `Swarm "${swarm.name}" has ${activeSwarmAgents.length} active agents, minimum required: ${swarm.minAgents}`,
          affectedEntities: [swarm._id],
          autoFixApplied: false,
          recommendedActions: ["Add more agents to swarm", "Reduce minimum agent requirement", "Check agent health"]
        });
      }

      // Check swarm efficiency
      if (swarm.efficiency < 40 && swarm.createdAt < now - 30 * 60 * 1000) { // Running for > 30 minutes
        healthReport.issues.push({
          type: "low_efficiency_swarm",
          severity: "medium",
          description: `Swarm "${swarm.name}" has low efficiency: ${swarm.efficiency}%`,
          affectedEntities: [swarm._id],
          autoFixApplied: false,
          recommendedActions: ["Optimize swarm configuration", "Balance workload", "Review task assignments"]
        });
      }
    }

    // Check for stuck tasks
    const pendingTasks = await ctx.db
      .query("tasks")
      .withIndex("by_status", (q) => q.eq("status", "pending"))
      .collect();

    const oldPendingTasks = pendingTasks.filter(task => 
      task.createdAt < now - 60 * 60 * 1000 // Pending for > 1 hour
    );

    if (oldPendingTasks.length > 0) {
      healthReport.issues.push({
        type: "stuck_tasks",
        severity: "medium",
        description: `${oldPendingTasks.length} tasks have been pending for over 1 hour`,
        affectedEntities: oldPendingTasks.map(task => task._id),
        autoFixApplied: false,
        recommendedActions: ["Review task assignments", "Check agent availability", "Reassign tasks"]
      });
    }

    // Check for blocked tasks
    const blockedTasks = await ctx.db
      .query("tasks")
      .withIndex("by_status", (q) => q.eq("status", "blocked"))
      .collect();

    if (blockedTasks.length > 0) {
      const longBlockedTasks = blockedTasks.filter(task =>
        task.updatedAt < now - 2 * 60 * 60 * 1000 // Blocked for > 2 hours
      );

      if (longBlockedTasks.length > 0) {
        healthReport.issues.push({
          type: "long_blocked_tasks",
          severity: "high",
          description: `${longBlockedTasks.length} tasks have been blocked for over 2 hours`,
          affectedEntities: longBlockedTasks.map(task => task._id),
          autoFixApplied: false,
          recommendedActions: ["Review task dependencies", "Resolve blocking issues", "Consider task cancellation"]
        });
      }
    }

    // Check system memory usage
    const recentMemories = await ctx.db
      .query("collectiveMemory")
      .order("desc")
      .take(1000);

    const memorySize = recentMemories.reduce((size, memory) => 
      size + memory.content.length + JSON.stringify(memory.metadata).length, 0
    );

    if (memorySize > 50 * 1024 * 1024) { // > 50MB
      healthReport.issues.push({
        type: "high_memory_usage",
        severity: "medium",
        description: `Collective memory size is ${Math.round(memorySize / 1024 / 1024)}MB`,
        affectedEntities: [],
        autoFixApplied: false,
        recommendedActions: ["Optimize collective memory", "Clean up stale memories", "Implement memory limits"]
      });
    }

    // Determine overall system health
    const criticalIssues = healthReport.issues.filter(issue => issue.severity === "critical");
    const highIssues = healthReport.issues.filter(issue => issue.severity === "high");

    if (criticalIssues.length > 0) {
      healthReport.systemHealth = "critical";
    } else if (highIssues.length > 0 || healthReport.metrics.healthyAgents / Math.max(1, healthReport.metrics.totalAgents) < 0.7) {
      healthReport.systemHealth = "degraded";
    }

    // Log health check results
    await ctx.db.insert("events", {
      type: "system",
      source: "system",
      sourceId: "health_monitor",
      title: "System Health Check",
      message: `System health: ${healthReport.systemHealth} - ${healthReport.issues.length} issues detected`,
      data: JSON.stringify({
        systemHealth: healthReport.systemHealth,
        totalIssues: healthReport.issues.length,
        criticalIssues: criticalIssues.length,
        highIssues: highIssues.length,
        metrics: healthReport.metrics,
        recoveryActions: healthReport.recoveryActions
      }),
      severity: healthReport.systemHealth === "critical" ? "critical" : 
               healthReport.systemHealth === "degraded" ? "error" : "info",
      targetAgents: [],
      targetSwarms: [],
      broadcast: false,
      processed: true,
      acknowledged: [],
      timestamp: now
    });

    return healthReport;
  }
});

// Automatic recovery for failed agents
export const recoverFailedAgent = mutation({
  args: {
    agentId: v.id("agents"),
    recoveryStrategy: v.optional(v.union(
      v.literal("restart"),
      v.literal("reset"),
      v.literal("replace")
    ))
  },
  handler: async (ctx, args) => {
    const now = Date.now();

    const agent = await ctx.db.get(args.agentId);
    if (!agent) {
      throw new Error("Agent not found");
    }

    const strategy = args.recoveryStrategy || determineRecoveryStrategy(agent);
    const recoveryLog = [];

    switch (strategy) {
      case "restart":
        // Restart agent by resetting status and health
        await ctx.db.patch(args.agentId, {
          status: "initializing",
          healthScore: Math.min(100, agent.healthScore + 20),
          currentTask: undefined,
          lastHeartbeat: now,
          updatedAt: now
        });

        recoveryLog.push("Agent status reset to initializing");
        recoveryLog.push("Health score improved");
        break;

      case "reset":
        // Full reset of agent state
        await ctx.db.patch(args.agentId, {
          status: "initializing",
          healthScore: 100,
          errorCount: 0,
          currentTask: undefined,
          activeConnections: 0,
          cpuUsage: undefined,
          memoryUsage: undefined,
          lastHeartbeat: now,
          updatedAt: now
        });

        // Clear agent-specific memories
        const agentMemories = await ctx.db
          .query("collectiveMemory")
          .withIndex("by_owner_agent", (q) => q.eq("ownerAgent", args.agentId))
          .filter((q) => q.eq(q.field("accessLevel"), "private"))
          .collect();

        for (const memory of agentMemories) {
          await ctx.db.delete(memory._id);
        }

        recoveryLog.push("Agent fully reset");
        recoveryLog.push(`Cleared ${agentMemories.length} private memories`);
        break;

      case "replace":
        // Create a new agent with similar configuration
        const newAgentId = await ctx.db.insert("agents", {
          agentId: `${agent.agentId}_recovered_${now}`,
          name: `${agent.name} (Recovered)`,
          type: agent.type,
          role: agent.role,
          status: "initializing",
          capabilities: agent.capabilities,
          assignedSwarm: agent.assignedSwarm,
          parentAgent: agent.parentAgent,
          childAgents: [],
          lastHeartbeat: now,
          healthScore: 100,
          errorCount: 0,
          tasksCompleted: 0,
          activeConnections: 0,
          anthropicModelId: agent.anthropicModelId,
          systemPrompt: agent.systemPrompt,
          contextWindow: agent.contextWindow,
          createdAt: now,
          updatedAt: now,
          version: agent.version
        });

        // Update swarm membership
        if (agent.assignedSwarm) {
          const swarm = await ctx.db.get(agent.assignedSwarm);
          if (swarm) {
            const updatedMembers = swarm.memberAgents
              .filter(id => id !== args.agentId)
              .concat([newAgentId]);

            await ctx.db.patch(agent.assignedSwarm, {
              memberAgents: updatedMembers,
              updatedAt: now
            });
          }
        }

        // Terminate old agent
        await ctx.db.patch(args.agentId, {
          status: "terminated",
          updatedAt: now
        });

        // Reassign pending tasks
        const pendingTasks = await ctx.db
          .query("tasks")
          .withIndex("by_assigned_to", (q) => q.eq("assignedTo", args.agentId))
          .filter((q) => q.neq(q.field("status"), "completed"))
          .filter((q) => q.neq(q.field("status"), "failed"))
          .collect();

        for (const task of pendingTasks) {
          await ctx.db.patch(task._id, {
            assignedTo: newAgentId,
            assignedAt: now,
            updatedAt: now
          });
        }

        recoveryLog.push(`Created replacement agent: ${newAgentId}`);
        recoveryLog.push(`Reassigned ${pendingTasks.length} tasks`);
        recoveryLog.push("Original agent terminated");
        break;
    }

    // Log recovery action
    await ctx.db.insert("events", {
      type: "agent_spawned",
      source: "system",
      sourceId: "recovery_system",
      title: "Agent Recovery",
      message: `Agent ${agent.name} recovered using ${strategy} strategy`,
      data: JSON.stringify({
        originalAgentId: agent.agentId,
        agentName: agent.name,
        recoveryStrategy: strategy,
        recoveryLog,
        previousErrorCount: agent.errorCount,
        previousHealthScore: agent.healthScore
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
      recovered: true,
      strategy,
      recoveryLog,
      recoveredAt: now
    };
  }
});

// Recover from swarm failures
export const recoverFailedSwarm = mutation({
  args: {
    swarmId: v.id("swarms"),
    recoveryStrategy: v.optional(v.union(
      v.literal("rebalance"),
      v.literal("restart"),
      v.literal("dissolve_and_recreate")
    ))
  },
  handler: async (ctx, args) => {
    const now = Date.now();

    const swarm = await ctx.db.get(args.swarmId);
    if (!swarm) {
      throw new Error("Swarm not found");
    }

    const strategy = args.recoveryStrategy || "rebalance";
    const recoveryLog = [];

    // Get swarm agents
    const swarmAgents = await Promise.all(
      swarm.memberAgents.map(agentId => ctx.db.get(agentId))
    );

    const activeAgents = swarmAgents.filter(agent => 
      agent && (agent.status === "active" || agent.status === "working")
    );

    switch (strategy) {
      case "rebalance":
        // Redistribute tasks among healthy agents
        const allTasks = await ctx.db
          .query("tasks")
          .withIndex("by_assigned_swarm", (q) => q.eq("assignedSwarm", args.swarmId))
          .filter((q) => q.neq(q.field("status"), "completed"))
          .filter((q) => q.neq(q.field("status"), "failed"))
          .collect();

        const pendingTasks = allTasks.filter(task => task.status === "pending");
        const blockedTasks = allTasks.filter(task => task.status === "blocked");

        // Redistribute pending tasks
        for (let i = 0; i < pendingTasks.length; i++) {
          const task = pendingTasks[i];
          const targetAgent = activeAgents[i % activeAgents.length];
          
          if (targetAgent) {
            await ctx.db.patch(task._id, {
              assignedTo: targetAgent._id,
              assignedAt: now,
              updatedAt: now
            });
          }
        }

        // Unblock tasks where possible
        for (const blockedTask of blockedTasks) {
          // Simple unblocking - clear blocked dependencies
          await ctx.db.patch(blockedTask._id, {
            status: "pending",
            blockedBy: [],
            updatedAt: now
          });
        }

        await ctx.db.patch(args.swarmId, {
          state: "active",
          updatedAt: now
        });

        recoveryLog.push(`Redistributed ${pendingTasks.length} pending tasks`);
        recoveryLog.push(`Unblocked ${blockedTasks.length} blocked tasks`);
        recoveryLog.push("Swarm state reset to active");
        break;

      case "restart":
        // Reset all swarm agents
        for (const agent of swarmAgents) {
          if (agent && agent.status !== "terminated") {
            await ctx.db.patch(agent._id, {
              status: "initializing",
              currentTask: undefined,
              healthScore: Math.min(100, agent.healthScore + 10),
              lastHeartbeat: now,
              updatedAt: now
            });
          }
        }

        // Reset swarm state
        await ctx.db.patch(args.swarmId, {
          state: "initializing",
          efficiency: 0,
          throughput: 0,
          responseTime: 0,
          successRate: 0,
          updatedAt: now
        });

        recoveryLog.push(`Restarted ${swarmAgents.length} agents`);
        recoveryLog.push("Swarm metrics reset");
        break;

      case "dissolve_and_recreate":
        // Create new swarm with same configuration
        const newSwarmId = await ctx.db.insert("swarms", {
          name: `${swarm.name} (Recovered)`,
          description: `${swarm.description} - Auto-recovered from failure`,
          topology: swarm.topology,
          state: "initializing",
          objective: swarm.objective,
          priority: swarm.priority,
          coordinatorAgent: swarm.coordinatorAgent,
          memberAgents: activeAgents.map(agent => agent!._id),
          maxAgents: swarm.maxAgents,
          minAgents: swarm.minAgents,
          efficiency: 0,
          throughput: 0,
          responseTime: 0,
          successRate: 0,
          autoScale: swarm.autoScale,
          consensusThreshold: swarm.consensusThreshold,
          communicationProtocol: swarm.communicationProtocol,
          createdAt: now,
          updatedAt: now
        });

        // Update agent assignments
        for (const agent of activeAgents) {
          if (agent) {
            await ctx.db.patch(agent._id, {
              assignedSwarm: newSwarmId,
              updatedAt: now
            });
          }
        }

        // Reassign tasks
        const swarmTasks = await ctx.db
          .query("tasks")
          .withIndex("by_assigned_swarm", (q) => q.eq("assignedSwarm", args.swarmId))
          .filter((q) => q.neq(q.field("status"), "completed"))
          .filter((q) => q.neq(q.field("status"), "failed"))
          .collect();

        for (const task of swarmTasks) {
          await ctx.db.patch(task._id, {
            assignedSwarm: newSwarmId,
            status: "pending",
            assignedTo: undefined,
            updatedAt: now
          });
        }

        // Terminate old swarm
        await ctx.db.patch(args.swarmId, {
          state: "terminated",
          completedAt: now,
          updatedAt: now
        });

        recoveryLog.push(`Created new swarm: ${newSwarmId}`);
        recoveryLog.push(`Migrated ${activeAgents.length} agents`);
        recoveryLog.push(`Reassigned ${swarmTasks.length} tasks`);
        recoveryLog.push("Original swarm terminated");
        break;
    }

    // Log swarm recovery
    await ctx.db.insert("events", {
      type: "swarm_created",
      source: "system",
      sourceId: "recovery_system",
      title: "Swarm Recovery",
      message: `Swarm ${swarm.name} recovered using ${strategy} strategy`,
      data: JSON.stringify({
        originalSwarmId: args.swarmId,
        swarmName: swarm.name,
        recoveryStrategy: strategy,
        recoveryLog,
        activeAgentsCount: activeAgents.length,
        totalAgentsCount: swarmAgents.length
      }),
      severity: "warning",
      targetAgents: activeAgents.map(agent => agent!._id),
      targetSwarms: strategy === "dissolve_and_recreate" ? [] : [args.swarmId],
      broadcast: false,
      processed: false,
      acknowledged: [],
      timestamp: now
    });

    return {
      recovered: true,
      strategy,
      recoveryLog,
      recoveredAt: now,
      activeAgentsRecovered: activeAgents.length
    };
  }
});

// Emergency system recovery
export const emergencySystemRecovery = action({
  args: {
    recoveryLevel: v.union(
      v.literal("soft"),
      v.literal("hard"),
      v.literal("complete")
    )
  },
  handler: async (ctx, args) => {
    const now = Date.now();
    const recoveryLog = [];

    switch (args.recoveryLevel) {
      case "soft":
        // Reset all stale agents
        const staleAgents = await ctx.runQuery(ctx => ctx.db
          .query("agents")
          .withIndex("by_last_heartbeat")
          .filter((q) => q.lt(q.field("lastHeartbeat"), now - 10 * 60 * 1000))
          .filter((q) => q.neq(q.field("status"), "terminated"))
          .collect()
        );

        for (const agent of staleAgents) {
          await ctx.runMutation(ctx => ctx.db.patch(agent._id, {
            status: "initializing",
            healthScore: 50,
            lastHeartbeat: now,
            updatedAt: now
          }));
        }

        // Unblock all blocked tasks
        const blockedTasks = await ctx.runQuery(ctx => ctx.db
          .query("tasks")
          .withIndex("by_status", (q) => q.eq("status", "blocked"))
          .collect()
        );

        for (const task of blockedTasks) {
          await ctx.runMutation(ctx => ctx.db.patch(task._id, {
            status: "pending",
            blockedBy: [],
            updatedAt: now
          }));
        }

        recoveryLog.push(`Reset ${staleAgents.length} stale agents`);
        recoveryLog.push(`Unblocked ${blockedTasks.length} tasks`);
        break;

      case "hard":
        // Reset all agents
        const allAgents = await ctx.runQuery(ctx => ctx.db
          .query("agents")
          .filter((q) => q.neq(q.field("status"), "terminated"))
          .collect()
        );

        for (const agent of allAgents) {
          await ctx.runMutation(ctx => ctx.db.patch(agent._id, {
            status: "initializing",
            healthScore: 100,
            errorCount: 0,
            currentTask: undefined,
            activeConnections: 0,
            lastHeartbeat: now,
            updatedAt: now
          }));
        }

        // Reset all swarms
        const allSwarms = await ctx.runQuery(ctx => ctx.db
          .query("swarms")
          .filter((q) => q.neq(q.field("state"), "terminated"))
          .collect()
        );

        for (const swarm of allSwarms) {
          await ctx.runMutation(ctx => ctx.db.patch(swarm._id, {
            state: "initializing",
            efficiency: 0,
            throughput: 0,
            responseTime: 0,
            successRate: 0,
            updatedAt: now
          }));
        }

        // Reset all tasks
        const inProgressTasks = await ctx.runQuery(ctx => ctx.db
          .query("tasks")
          .filter((q) => q.neq(q.field("status"), "completed"))
          .filter((q) => q.neq(q.field("status"), "failed"))
          .collect()
        );

        for (const task of inProgressTasks) {
          await ctx.runMutation(ctx => ctx.db.patch(task._id, {
            status: "pending",
            assignedTo: undefined,
            progress: 0,
            blockedBy: [],
            updatedAt: now
          }));
        }

        recoveryLog.push(`Reset ${allAgents.length} agents`);
        recoveryLog.push(`Reset ${allSwarms.length} swarms`);
        recoveryLog.push(`Reset ${inProgressTasks.length} tasks`);
        break;

      case "complete":
        // Clear all expired memories
        await ctx.runMutation(ctx => 
          ctx.db.query("collectiveMemory").collect()
        ).then(memories => Promise.all(
          memories
            .filter(memory => memory.expiresAt && memory.expiresAt < now)
            .map(memory => ctx.runMutation(ctx => ctx.db.delete(memory._id)))
        ));

        // Clear old events
        const oldEvents = await ctx.runQuery(ctx => ctx.db
          .query("events")
          .withIndex("by_timestamp")
          .filter((q) => q.lt(q.field("timestamp"), now - 24 * 60 * 60 * 1000)) // Older than 24 hours
          .collect()
        );

        for (const event of oldEvents) {
          await ctx.runMutation(ctx => ctx.db.delete(event._id));
        }

        // Clear old metrics
        const oldMetrics = await ctx.runQuery(ctx => ctx.db
          .query("metrics")
          .withIndex("by_timestamp")
          .filter((q) => q.lt(q.field("timestamp"), now - 7 * 24 * 60 * 60 * 1000)) // Older than 7 days
          .collect()
        );

        for (const metric of oldMetrics) {
          await ctx.runMutation(ctx => ctx.db.delete(metric._id));
        }

        recoveryLog.push("Cleaned up expired memories");
        recoveryLog.push(`Deleted ${oldEvents.length} old events`);
        recoveryLog.push(`Deleted ${oldMetrics.length} old metrics`);

        // Also perform hard recovery
        const hardRecoveryResult = await ctx.runAction("recovery:emergencySystemRecovery", {
          recoveryLevel: "hard"
        });
        
        recoveryLog.push(...(hardRecoveryResult as any).recoveryLog);
        break;
    }

    // Log emergency recovery
    await ctx.runMutation(ctx => ctx.db.insert("events", {
      type: "system",
      source: "system",
      sourceId: "emergency_recovery",
      title: "Emergency System Recovery",
      message: `Emergency ${args.recoveryLevel} recovery completed`,
      data: JSON.stringify({
        recoveryLevel: args.recoveryLevel,
        recoveryLog,
        timestamp: now
      }),
      severity: "critical",
      targetAgents: [],
      targetSwarms: [],
      broadcast: true,
      processed: true,
      acknowledged: [],
      timestamp: now
    }));

    return {
      recovered: true,
      recoveryLevel: args.recoveryLevel,
      recoveryLog,
      recoveredAt: now
    };
  }
});

// Helper functions
function determineRecoveryStrategy(agent: Doc<"agents">): "restart" | "reset" | "replace" {
  // Determine recovery strategy based on agent state
  if (agent.errorCount > 10) {
    return "replace";
  } else if (agent.errorCount > 5 || agent.healthScore < 20) {
    return "reset";
  } else {
    return "restart";
  }
}