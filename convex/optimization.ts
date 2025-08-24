import { mutation, action } from "./_generated/server";
import { v } from "convex/values";
import { Doc, Id } from "./_generated/dataModel";

// Performance optimization and monitoring functions

// Auto-optimize swarm configuration based on performance metrics
export const optimizeSwarmConfiguration = mutation({
  args: {
    swarmId: v.id("swarms"),
    optimizationGoal: v.union(
      v.literal("efficiency"),
      v.literal("throughput"),
      v.literal("quality"),
      v.literal("cost")
    )
  },
  handler: async (ctx, args) => {
    const now = Date.now();

    const swarm = await ctx.db.get(args.swarmId);
    if (!swarm) {
      throw new Error("Swarm not found");
    }

    // Get recent performance metrics for the swarm
    const timeWindow = 60 * 60 * 1000; // 1 hour
    const metrics = await ctx.db
      .query("metrics")
      .withIndex("by_type_and_entity", (q) =>
        q.eq("metricType", "swarm_efficiency")
         .eq("entityType", "swarm")
         .eq("entityId", args.swarmId)
      )
      .filter((q) => q.gte(q.field("timestamp"), now - timeWindow))
      .collect();

    if (metrics.length < 5) {
      return {
        optimized: false,
        reason: "Insufficient performance data for optimization"
      };
    }

    const avgEfficiency = metrics.reduce((sum, m) => sum + m.value, 0) / metrics.length;
    const currentMemberCount = swarm.memberAgents.length;

    // Optimization recommendations based on goal and current performance
    const recommendations = generateOptimizationRecommendations(
      swarm,
      avgEfficiency,
      args.optimizationGoal,
      metrics
    );

    if (recommendations.length === 0) {
      return {
        optimized: false,
        reason: "No optimization opportunities identified"
      };
    }

    // Apply the most impactful recommendation
    const primaryRecommendation = recommendations[0];
    await applyOptimizationRecommendation(ctx, args.swarmId, primaryRecommendation);

    // Log optimization event
    await ctx.db.insert("events", {
      type: "communication",
      source: "system",
      sourceId: "optimizer",
      title: "Swarm Optimized",
      message: `Swarm ${swarm.name} optimized for ${args.optimizationGoal}: ${primaryRecommendation.description}`,
      data: JSON.stringify({
        swarmId: args.swarmId,
        swarmName: swarm.name,
        optimizationGoal: args.optimizationGoal,
        avgEfficiency,
        appliedRecommendation: primaryRecommendation,
        allRecommendations: recommendations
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
      optimized: true,
      appliedRecommendation: primaryRecommendation,
      allRecommendations: recommendations,
      optimizedAt: now
    };
  }
});

// Auto-balance workload across agents in a swarm
export const balanceSwarmWorkload = mutation({
  args: {
    swarmId: v.id("swarms")
  },
  handler: async (ctx, args) => {
    const now = Date.now();

    const swarm = await ctx.db.get(args.swarmId);
    if (!swarm) {
      throw new Error("Swarm not found");
    }

    // Get all agents in the swarm
    const agents = await Promise.all(
      swarm.memberAgents.map(agentId => ctx.db.get(agentId))
    );

    const activeAgents = agents.filter(agent => 
      agent && agent.status !== "terminated" && agent.status !== "error"
    ) as Doc<"agents">[];

    if (activeAgents.length < 2) {
      return {
        balanced: false,
        reason: "Insufficient active agents for workload balancing"
      };
    }

    // Get current task assignments
    const allTasks = await ctx.db
      .query("tasks")
      .withIndex("by_assigned_swarm", (q) => q.eq("assignedSwarm", args.swarmId))
      .filter((q) => q.neq(q.field("status"), "completed"))
      .filter((q) => q.neq(q.field("status"), "failed"))
      .collect();

    // Calculate current workload distribution
    const agentWorkloads: Record<string, {
      agent: Doc<"agents">;
      taskCount: number;
      totalProgress: number;
      avgHealthScore: number;
      capacity: number;
    }> = {};

    activeAgents.forEach(agent => {
      const agentTasks = allTasks.filter(task => task.assignedTo === agent._id);
      const totalProgress = agentTasks.reduce((sum, task) => sum + task.progress, 0);
      
      // Calculate capacity based on health score and type
      const typeMultiplier = agent.type === "coordinator" ? 1.5 : 1.0;
      const capacity = (agent.healthScore / 100) * typeMultiplier * 10; // Base capacity of 10 tasks

      agentWorkloads[agent._id] = {
        agent,
        taskCount: agentTasks.length,
        totalProgress,
        avgHealthScore: agent.healthScore,
        capacity
      };
    });

    // Identify workload imbalances
    const workloadEntries = Object.values(agentWorkloads);
    const avgTaskCount = workloadEntries.reduce((sum, w) => sum + w.taskCount, 0) / workloadEntries.length;
    const maxTaskCount = Math.max(...workloadEntries.map(w => w.taskCount));
    const minTaskCount = Math.min(...workloadEntries.map(w => w.taskCount));

    // Check if rebalancing is needed
    const imbalanceThreshold = Math.max(2, Math.ceil(avgTaskCount * 0.3));
    if (maxTaskCount - minTaskCount < imbalanceThreshold) {
      return {
        balanced: false,
        reason: "Workload is already well balanced",
        currentDistribution: workloadEntries.map(w => ({
          agentName: w.agent.name,
          taskCount: w.taskCount,
          capacity: w.capacity
        }))
      };
    }

    // Perform workload balancing
    const balancingActions = [];
    const overloadedAgents = workloadEntries.filter(w => w.taskCount > avgTaskCount + imbalanceThreshold/2);
    const underloadedAgents = workloadEntries.filter(w => w.taskCount < avgTaskCount - imbalanceThreshold/2);

    for (const overloaded of overloadedAgents) {
      const excessTasks = Math.floor((overloaded.taskCount - avgTaskCount) / 2);
      const tasksToMove = allTasks
        .filter(task => task.assignedTo === overloaded.agent._id && task.status === "pending")
        .slice(0, excessTasks);

      for (const task of tasksToMove) {
        // Find best underloaded agent for this task
        const bestAgent = underloadedAgents
          .filter(u => u.taskCount < u.capacity)
          .sort((a, b) => {
            // Prefer agents with matching capabilities
            const aMatches = task.requiredCapabilities.filter(cap => 
              a.agent.capabilities.includes(cap)
            ).length;
            const bMatches = task.requiredCapabilities.filter(cap => 
              b.agent.capabilities.includes(cap)
            ).length;
            
            if (aMatches !== bMatches) return bMatches - aMatches;
            
            // Then by available capacity
            return (b.capacity - b.taskCount) - (a.capacity - a.taskCount);
          })[0];

        if (bestAgent) {
          await ctx.db.patch(task._id, {
            assignedTo: bestAgent.agent._id,
            assignedAt: now,
            updatedAt: now
          });

          balancingActions.push({
            taskId: task._id,
            taskTitle: task.title,
            fromAgent: overloaded.agent.name,
            toAgent: bestAgent.agent.name
          });

          // Update workload tracking
          overloaded.taskCount -= 1;
          bestAgent.taskCount += 1;
        }
      }
    }

    if (balancingActions.length > 0) {
      // Log workload balancing event
      await ctx.db.insert("events", {
        type: "communication",
        source: "system",
        sourceId: "workload_balancer",
        title: "Workload Balanced",
        message: `Balanced workload in swarm ${swarm.name}: moved ${balancingActions.length} tasks`,
        data: JSON.stringify({
          swarmId: args.swarmId,
          swarmName: swarm.name,
          balancingActions,
          previousDistribution: workloadEntries.map(w => ({
            agentName: w.agent.name,
            taskCount: w.taskCount + balancingActions.filter(a => a.toAgent === w.agent.name).length - balancingActions.filter(a => a.fromAgent === w.agent.name).length
          })),
          newDistribution: workloadEntries.map(w => ({
            agentName: w.agent.name,
            taskCount: w.taskCount
          }))
        }),
        severity: "info",
        targetAgents: swarm.memberAgents,
        targetSwarms: [args.swarmId],
        broadcast: false,
        processed: false,
        acknowledged: [],
        timestamp: now
      });
    }

    return {
      balanced: true,
      tasksMoved: balancingActions.length,
      balancingActions,
      finalDistribution: workloadEntries.map(w => ({
        agentName: w.agent.name,
        taskCount: w.taskCount,
        capacity: w.capacity,
        utilization: Math.round((w.taskCount / w.capacity) * 100)
      })),
      balancedAt: now
    };
  }
});

// Optimize collective memory by cleaning up stale or low-value entries
export const optimizeCollectiveMemory = mutation({
  args: {
    swarmId: v.optional(v.id("swarms")),
    aggressiveness: v.optional(v.union(
      v.literal("conservative"),
      v.literal("moderate"),
      v.literal("aggressive")
    ))
  },
  handler: async (ctx, args) => {
    const now = Date.now();
    const aggressiveness = args.aggressiveness || "moderate";

    // Define cleanup thresholds based on aggressiveness
    const thresholds = {
      conservative: {
        minConfidence: 0.3,
        maxAge: 7 * 24 * 60 * 60 * 1000, // 7 days
        maxUnusedAge: 3 * 24 * 60 * 60 * 1000, // 3 days
        minAccessCount: 1
      },
      moderate: {
        minConfidence: 0.4,
        maxAge: 5 * 24 * 60 * 60 * 1000, // 5 days
        maxUnusedAge: 2 * 24 * 60 * 60 * 1000, // 2 days
        minAccessCount: 2
      },
      aggressive: {
        minConfidence: 0.5,
        maxAge: 3 * 24 * 60 * 60 * 1000, // 3 days
        maxUnusedAge: 1 * 24 * 60 * 60 * 1000, // 1 day
        minAccessCount: 3
      }
    };

    const threshold = thresholds[aggressiveness];

    // Query memories based on scope
    let memories;
    if (args.swarmId) {
      memories = await ctx.db
        .query("collectiveMemory")
        .withIndex("by_owner_swarm", (q) => q.eq("ownerSwarm", args.swarmId))
        .collect();
    } else {
      memories = await ctx.db.query("collectiveMemory").collect();
    }

    // Filter memories to be removed
    const memoriesToRemove = memories.filter(memory => {
      const age = now - memory.createdAt;
      const unusedAge = now - memory.accessedAt;
      const confidence = memory.metadata.confidence;

      // Skip if already expired (will be cleaned up separately)
      if (memory.expiresAt && memory.expiresAt < now) return false;

      // Remove if confidence is too low
      if (confidence < threshold.minConfidence) return true;

      // Remove if too old
      if (age > threshold.maxAge) return true;

      // Remove if unused for too long and low access count
      if (unusedAge > threshold.maxUnusedAge && memory.accessCount < threshold.minAccessCount) return true;

      // Remove duplicate or near-duplicate memories
      const similarMemories = memories.filter(m => 
        m._id !== memory._id &&
        m.key.includes(memory.key.split('_')[0]) &&
        m.memoryType === memory.memoryType &&
        m.scope === memory.scope
      );

      if (similarMemories.length > 0) {
        // Keep the most recent or most accessed one
        const betterMemories = similarMemories.filter(m => 
          m.accessCount > memory.accessCount || 
          (m.accessCount === memory.accessCount && m.createdAt > memory.createdAt)
        );
        return betterMemories.length > 0;
      }

      return false;
    });

    // Identify memories to update (consolidate similar ones)
    const memoriesToConsolidate = findMemoriesToConsolidate(memories);

    // Remove identified memories
    let removedCount = 0;
    for (const memory of memoriesToRemove) {
      await ctx.db.delete(memory._id);
      removedCount++;
    }

    // Consolidate similar memories
    let consolidatedCount = 0;
    for (const consolidation of memoriesToConsolidate) {
      const primaryMemory = consolidation.primary;
      const secondaryMemories = consolidation.secondary;

      // Merge content and metadata
      const mergedContent = [
        primaryMemory.content,
        ...secondaryMemories.map(m => m.content)
      ].join("\n---\n");

      const mergedTags = Array.from(new Set([
        ...primaryMemory.metadata.tags,
        ...secondaryMemories.flatMap(m => m.metadata.tags)
      ]));

      const totalAccessCount = primaryMemory.accessCount + 
        secondaryMemories.reduce((sum, m) => sum + m.accessCount, 0);

      const avgConfidence = (primaryMemory.metadata.confidence + 
        secondaryMemories.reduce((sum, m) => sum + m.metadata.confidence, 0)) / 
        (1 + secondaryMemories.length);

      // Update primary memory
      await ctx.db.patch(primaryMemory._id, {
        content: mergedContent,
        metadata: {
          ...primaryMemory.metadata,
          tags: mergedTags,
          confidence: avgConfidence,
          context: `Consolidated from ${secondaryMemories.length + 1} memories`
        },
        accessCount: totalAccessCount,
        updatedAt: now
      });

      // Remove secondary memories
      for (const secondaryMemory of secondaryMemories) {
        await ctx.db.delete(secondaryMemory._id);
        consolidatedCount++;
      }
    }

    // Log optimization results
    if (removedCount > 0 || consolidatedCount > 0) {
      await ctx.db.insert("events", {
        type: "communication",
        source: "system",
        sourceId: "memory_optimizer",
        title: "Collective Memory Optimized",
        message: `Memory optimization completed: removed ${removedCount} memories, consolidated ${consolidatedCount} memories`,
        data: JSON.stringify({
          swarmId: args.swarmId,
          aggressiveness,
          removedCount,
          consolidatedCount,
          totalMemoriesBefore: memories.length,
          totalMemoriesAfter: memories.length - removedCount - consolidatedCount + memoriesToConsolidate.length,
          thresholds: threshold
        }),
        severity: "info",
        targetAgents: [],
        targetSwarms: args.swarmId ? [args.swarmId] : [],
        broadcast: false,
        processed: true,
        acknowledged: [],
        timestamp: now
      });
    }

    return {
      optimized: true,
      removedCount,
      consolidatedCount,
      totalMemoriesProcessed: memories.length,
      aggressiveness,
      optimizedAt: now
    };
  }
});

// Analyze and optimize system resource usage
export const optimizeSystemResources = action({
  args: {},
  handler: async (ctx) => {
    const now = Date.now();

    // Get all active agents and their resource usage
    const activeAgents = await ctx.runQuery(ctx => ctx.db
      .query("agents")
      .filter((q) => q.neq(q.field("status"), "terminated"))
      .collect()
    );

    // Get recent resource usage metrics
    const timeWindow = 30 * 60 * 1000; // 30 minutes
    const resourceMetrics = await ctx.runQuery(ctx => ctx.db
      .query("metrics")
      .withIndex("by_type_and_entity", (q) =>
        q.eq("metricType", "resource_usage")
         .eq("entityType", "agent")
      )
      .filter((q) => q.gte(q.field("timestamp"), now - timeWindow))
      .collect()
    );

    // Analyze resource patterns
    const resourceAnalysis = analyzeResourceUsage(activeAgents, resourceMetrics);
    
    const optimizations = [];

    // Optimize high-resource agents
    for (const agent of resourceAnalysis.highResourceAgents) {
      if (agent.cpuUsage && agent.cpuUsage > 80) {
        // Suggest reducing agent workload
        const tasks = await ctx.runQuery(ctx => ctx.db
          .query("tasks")
          .withIndex("by_assigned_to", (q) => q.eq("assignedTo", agent._id))
          .filter((q) => q.eq(q.field("status"), "pending"))
          .collect()
        );

        if (tasks.length > 5) {
          optimizations.push({
            type: "reduce_workload",
            agentId: agent._id,
            agentName: agent.name,
            recommendation: `Reduce task load from ${tasks.length} to max 5 pending tasks`,
            priority: "high"
          });
        }
      }

      if (agent.memoryUsage && agent.memoryUsage > 85) {
        optimizations.push({
          type: "memory_cleanup",
          agentId: agent._id,
          agentName: agent.name,
          recommendation: "Clear agent-specific memory caches and temporary data",
          priority: agent.memoryUsage > 95 ? "critical" : "high"
        });
      }
    }

    // Optimize stale agents
    for (const agent of resourceAnalysis.staleAgents) {
      const timeSinceHeartbeat = now - agent.lastHeartbeat;
      
      if (timeSinceHeartbeat > 10 * 60 * 1000) { // 10 minutes
        optimizations.push({
          type: "agent_restart",
          agentId: agent._id,
          agentName: agent.name,
          recommendation: `Restart stale agent (${Math.round(timeSinceHeartbeat / 60000)} minutes since last heartbeat)`,
          priority: "medium"
        });
      }
    }

    // Apply high-priority optimizations automatically
    const appliedOptimizations = [];
    for (const optimization of optimizations) {
      if (optimization.priority === "critical" || optimization.priority === "high") {
        const applied = await applyResourceOptimization(ctx, optimization);
        if (applied) {
          appliedOptimizations.push(optimization);
        }
      }
    }

    // Log resource optimization results
    await ctx.runMutation(ctx => ctx.db.insert("events", {
      type: "communication",
      source: "system",
      sourceId: "resource_optimizer",
      title: "System Resources Optimized",
      message: `Resource optimization completed: ${appliedOptimizations.length} optimizations applied`,
      data: JSON.stringify({
        totalAgents: activeAgents.length,
        highResourceAgents: resourceAnalysis.highResourceAgents.length,
        staleAgents: resourceAnalysis.staleAgents.length,
        totalOptimizations: optimizations.length,
        appliedOptimizations: appliedOptimizations.length,
        avgCpuUsage: resourceAnalysis.avgCpuUsage,
        avgMemoryUsage: resourceAnalysis.avgMemoryUsage
      }),
      severity: "info",
      targetAgents: [],
      targetSwarms: [],
      broadcast: false,
      processed: true,
      acknowledged: [],
      timestamp: now
    }));

    return {
      optimized: true,
      totalOptimizationsIdentified: optimizations.length,
      appliedOptimizations: appliedOptimizations.length,
      resourceAnalysis,
      recommendations: optimizations,
      optimizedAt: now
    };
  }
});

// Helper functions for optimization

function generateOptimizationRecommendations(
  swarm: Doc<"swarms">,
  avgEfficiency: number,
  goal: string,
  metrics: Doc<"metrics">[]
): Array<{type: string, description: string, impact: string, priority: number}> {
  const recommendations = [];

  // Efficiency-based recommendations
  if (avgEfficiency < 60) {
    if (swarm.memberAgents.length > swarm.minAgents) {
      recommendations.push({
        type: "reduce_agents",
        description: "Reduce agent count to improve focus and coordination",
        impact: "medium",
        priority: 3
      });
    }

    if (swarm.topology === "mesh" && swarm.memberAgents.length > 8) {
      recommendations.push({
        type: "change_topology",
        description: "Change from mesh to hierarchical topology for better coordination",
        impact: "high",
        priority: 2
      });
    }
  }

  if (avgEfficiency > 85 && goal === "throughput") {
    if (swarm.memberAgents.length < swarm.maxAgents && swarm.autoScale) {
      recommendations.push({
        type: "increase_agents",
        description: "Add more agents to increase throughput",
        impact: "high",
        priority: 1
      });
    }
  }

  // Throughput-based recommendations
  if (goal === "throughput" && swarm.throughput < 50) {
    recommendations.push({
      type: "optimize_communication",
      description: "Reduce communication overhead by batching messages",
      impact: "medium",
      priority: 2
    });
  }

  // Quality-based recommendations
  if (goal === "quality" && swarm.consensusThreshold < 0.8) {
    recommendations.push({
      type: "increase_consensus",
      description: "Increase consensus threshold to improve decision quality",
      impact: "medium",
      priority: 2
    });
  }

  return recommendations.sort((a, b) => a.priority - b.priority);
}

async function applyOptimizationRecommendation(ctx: any, swarmId: Id<"swarms">, recommendation: any) {
  const now = Date.now();

  switch (recommendation.type) {
    case "reduce_agents":
      // Implementation would involve removing least productive agents
      break;
      
    case "increase_agents":
      await ctx.db.patch(swarmId, {
        state: "scaling",
        updatedAt: now
      });
      break;
      
    case "change_topology":
      await ctx.db.patch(swarmId, {
        topology: "hierarchical",
        updatedAt: now
      });
      break;
      
    case "increase_consensus":
      await ctx.db.patch(swarmId, {
        consensusThreshold: Math.min(0.9, recommendation.newThreshold || 0.8),
        updatedAt: now
      });
      break;
  }
}

function findMemoriesToConsolidate(memories: Doc<"collectiveMemory">[]): Array<{
  primary: Doc<"collectiveMemory">;
  secondary: Doc<"collectiveMemory">[];
}> {
  const consolidations = [];
  const processed = new Set();

  for (const memory of memories) {
    if (processed.has(memory._id)) continue;

    const similar = memories.filter(m => 
      m._id !== memory._id &&
      !processed.has(m._id) &&
      m.memoryType === memory.memoryType &&
      m.scope === memory.scope &&
      m.ownerAgent === memory.ownerAgent &&
      calculateMemorySimilarity(memory, m) > 0.7
    );

    if (similar.length > 0) {
      // Choose primary (most accessed or most recent)
      const candidates = [memory, ...similar];
      const primary = candidates.reduce((best, current) => 
        current.accessCount > best.accessCount ||
        (current.accessCount === best.accessCount && current.createdAt > best.createdAt)
          ? current
          : best
      );

      const secondary = candidates.filter(m => m._id !== primary._id);

      consolidations.push({ primary, secondary });
      
      // Mark all as processed
      processed.add(primary._id);
      secondary.forEach(m => processed.add(m._id));
    }
  }

  return consolidations;
}

function calculateMemorySimilarity(memory1: Doc<"collectiveMemory">, memory2: Doc<"collectiveMemory">): number {
  // Simple similarity calculation based on tags and key patterns
  const tags1 = new Set(memory1.metadata.tags);
  const tags2 = new Set(memory2.metadata.tags);
  
  const commonTags = [...tags1].filter(tag => tags2.has(tag));
  const allTags = new Set([...tags1, ...tags2]);
  
  const tagSimilarity = commonTags.length / allTags.size;
  
  // Key similarity (simple string comparison)
  const key1Words = memory1.key.split('_');
  const key2Words = memory2.key.split('_');
  const commonWords = key1Words.filter(word => key2Words.includes(word));
  const keySimilarity = commonWords.length / Math.max(key1Words.length, key2Words.length);
  
  return (tagSimilarity * 0.7) + (keySimilarity * 0.3);
}

function analyzeResourceUsage(agents: Doc<"agents">[], metrics: Doc<"metrics">[]) {
  const now = Date.now();
  
  const highResourceAgents = agents.filter(agent => 
    (agent.cpuUsage && agent.cpuUsage > 75) || 
    (agent.memoryUsage && agent.memoryUsage > 80)
  );

  const staleAgents = agents.filter(agent => 
    (now - agent.lastHeartbeat) > 5 * 60 * 1000 && // 5 minutes
    agent.status !== "terminated"
  );

  const avgCpuUsage = agents
    .filter(agent => agent.cpuUsage !== undefined)
    .reduce((sum, agent) => sum + (agent.cpuUsage || 0), 0) / 
    Math.max(1, agents.filter(agent => agent.cpuUsage !== undefined).length);

  const avgMemoryUsage = agents
    .filter(agent => agent.memoryUsage !== undefined)
    .reduce((sum, agent) => sum + (agent.memoryUsage || 0), 0) / 
    Math.max(1, agents.filter(agent => agent.memoryUsage !== undefined).length);

  return {
    highResourceAgents,
    staleAgents,
    avgCpuUsage: Math.round(avgCpuUsage),
    avgMemoryUsage: Math.round(avgMemoryUsage),
    totalAgents: agents.length,
    activeAgents: agents.filter(agent => agent.status === "active").length
  };
}

async function applyResourceOptimization(ctx: any, optimization: any): Promise<boolean> {
  const now = Date.now();

  try {
    switch (optimization.type) {
      case "reduce_workload":
        // Move some pending tasks to other agents
        const tasks = await ctx.runQuery(ctx => ctx.db
          .query("tasks")
          .withIndex("by_assigned_to", (q) => q.eq("assignedTo", optimization.agentId))
          .filter((q) => q.eq(q.field("status"), "pending"))
          .take(3) // Move 3 tasks
        );

        for (const task of tasks) {
          await ctx.runMutation(ctx => ctx.db.patch(task._id, {
            assignedTo: undefined,
            status: "pending",
            updatedAt: now
          }));
        }
        return true;

      case "memory_cleanup":
        // Trigger memory cleanup for the agent (implementation dependent)
        await ctx.runMutation(ctx => ctx.db.patch(optimization.agentId, {
          updatedAt: now
        }));
        return true;

      case "agent_restart":
        // Mark agent for restart
        await ctx.runMutation(ctx => ctx.db.patch(optimization.agentId, {
          status: "initializing",
          updatedAt: now
        }));
        return true;

      default:
        return false;
    }
  } catch (error) {
    console.warn(`Failed to apply resource optimization ${optimization.type}:`, error);
    return false;
  }
}