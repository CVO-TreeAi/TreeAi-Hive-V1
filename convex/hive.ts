import { mutation, query, action } from "./_generated/server";
import { v } from "convex/values";

// MARK: - Agent Management Mutations

export const spawnAgent = mutation({
  args: {
    agentId: v.string(),
    role: v.union(
      v.literal("coordinator"),
      v.literal("analyzer"),
      v.literal("processor"), 
      v.literal("synthesizer"),
      v.literal("specialist"),
      v.literal("optimizer")
    ),
    capabilities: v.array(v.string()),
  },
  handler: async (ctx, { agentId, role, capabilities }) => {
    const agent = await ctx.db.insert("agents", {
      agentId,
      role,
      status: "initializing",
      efficiency: 0.8,
      currentTask: undefined,
      spawnedAt: Date.now(),
      lastHeartbeat: Date.now(),
      capabilities,
      workload: 0,
      totalTasksCompleted: 0,
      averageTaskDuration: 0,
    });

    // Log agent spawn event
    await ctx.db.insert("events", {
      eventId: `event_${Date.now()}_${Math.random()}`,
      eventType: "agent_spawned",
      agentId,
      swarmId: undefined,
      taskId: undefined,
      details: {
        description: `Agent ${role} spawned with capabilities: ${capabilities.join(", ")}`,
        metadata: { role, capabilities },
      },
      timestamp: Date.now(),
      severity: "info",
    });

    return agent;
  },
});

export const updateAgentStatus = mutation({
  args: {
    agentId: v.string(),
    status: v.union(
      v.literal("initializing"),
      v.literal("ready"),
      v.literal("working"),
      v.literal("error"),
      v.literal("optimizing")
    ),
    efficiency: v.optional(v.number()),
    currentTask: v.optional(v.string()),
  },
  handler: async (ctx, { agentId, status, efficiency, currentTask }) => {
    const agent = await ctx.db
      .query("agents")
      .filter((q) => q.eq(q.field("agentId"), agentId))
      .first();

    if (!agent) {
      throw new Error(`Agent ${agentId} not found`);
    }

    await ctx.db.patch(agent._id, {
      status,
      efficiency: efficiency ?? agent.efficiency,
      currentTask,
      lastHeartbeat: Date.now(),
    });

    return agent._id;
  },
});

export const removeAgent = mutation({
  args: { agentId: v.string() },
  handler: async (ctx, { agentId }) => {
    const agent = await ctx.db
      .query("agents")
      .filter((q) => q.eq(q.field("agentId"), agentId))
      .first();

    if (agent) {
      await ctx.db.delete(agent._id);
      
      // Log termination event
      await ctx.db.insert("events", {
        eventId: `event_${Date.now()}_${Math.random()}`,
        eventType: "agent_terminated",
        agentId,
        swarmId: undefined,
        taskId: undefined,
        details: {
          description: `Agent ${agent.role} terminated`,
          metadata: { reason: "manual_removal" },
        },
        timestamp: Date.now(),
        severity: "info",
      });
    }

    return agent?._id;
  },
});

// MARK: - Swarm Coordination Mutations

export const createSwarm = mutation({
  args: {
    swarmId: v.string(),
    topology: v.union(
      v.literal("hierarchical"),
      v.literal("mesh"),
      v.literal("collective"),
      v.literal("adaptive")
    ),
    agents: v.array(v.string()),
    objective: v.optional(v.string()),
  },
  handler: async (ctx, { swarmId, topology, agents, objective }) => {
    const swarm = await ctx.db.insert("swarms", {
      swarmId,
      topology,
      agents,
      status: "active",
      efficiency: 1.0,
      createdAt: Date.now(),
      lastOptimized: Date.now(),
      totalTasks: 0,
      completedTasks: 0,
      currentObjective: objective,
    });

    // Log swarm creation
    await ctx.db.insert("events", {
      eventId: `event_${Date.now()}_${Math.random()}`,
      eventType: "swarm_created",
      agentId: undefined,
      swarmId,
      taskId: undefined,
      details: {
        description: `Swarm created with ${topology} topology and ${agents.length} agents`,
        metadata: { topology, agents, objective },
      },
      timestamp: Date.now(),
      severity: "info",
    });

    return swarm;
  },
});

export const optimizeSwarm = mutation({
  args: { swarmId: v.string() },
  handler: async (ctx, { swarmId }) => {
    const swarm = await ctx.db
      .query("swarms")
      .filter((q) => q.eq(q.field("swarmId"), swarmId))
      .first();

    if (!swarm) {
      throw new Error(`Swarm ${swarmId} not found`);
    }

    // Calculate new efficiency based on agent performance
    const agents = await Promise.all(
      swarm.agents.map(async (agentId) => {
        return await ctx.db
          .query("agents")
          .filter((q) => q.eq(q.field("agentId"), agentId))
          .first();
      })
    );

    const validAgents = agents.filter(Boolean);
    const avgEfficiency = validAgents.length > 0 
      ? validAgents.reduce((sum, agent) => sum + (agent?.efficiency || 0), 0) / validAgents.length
      : 0;

    await ctx.db.patch(swarm._id, {
      efficiency: avgEfficiency,
      lastOptimized: Date.now(),
    });

    // Log optimization
    await ctx.db.insert("events", {
      eventId: `event_${Date.now()}_${Math.random()}`,
      eventType: "swarm_optimized",
      agentId: undefined,
      swarmId,
      taskId: undefined,
      details: {
        description: `Swarm optimized, new efficiency: ${(avgEfficiency * 100).toFixed(1)}%`,
        metadata: { oldEfficiency: swarm.efficiency, newEfficiency: avgEfficiency },
      },
      timestamp: Date.now(),
      severity: "info",
    });

    return swarm._id;
  },
});

// MARK: - Collective Memory Mutations

export const storeMemory = mutation({
  args: {
    memoryId: v.string(),
    content: v.string(),
    memoryType: v.union(
      v.literal("working"),
      v.literal("episodic"),
      v.literal("semantic"),
      v.literal("collective")
    ),
    confidence: v.number(),
    contributors: v.array(v.string()),
    tags: v.array(v.string()),
  },
  handler: async (ctx, { memoryId, content, memoryType, confidence, contributors, tags }) => {
    const memory = await ctx.db.insert("collectiveMemory", {
      memoryId,
      content,
      memoryType,
      confidence,
      timestamp: Date.now(),
      contributors,
      accessCount: 0,
      lastAccessed: Date.now(),
      relevanceScore: confidence,
      tags,
      relatedMemories: [],
    });

    // Log memory storage
    await ctx.db.insert("events", {
      eventId: `event_${Date.now()}_${Math.random()}`,
      eventType: "memory_stored",
      agentId: undefined,
      swarmId: undefined,
      taskId: undefined,
      details: {
        description: `Memory stored: ${content.substring(0, 50)}...`,
        metadata: { memoryType, confidence, contributors },
      },
      timestamp: Date.now(),
      severity: "info",
    });

    return memory;
  },
});

export const recallMemory = query({
  args: {
    query: v.string(),
    memoryType: v.optional(v.string()),
    minConfidence: v.optional(v.number()),
    limit: v.optional(v.number()),
  },
  handler: async (ctx, { query, memoryType, minConfidence = 0.5, limit = 10 }) => {
    let memories = ctx.db.query("collectiveMemory");

    // Filter by memory type if specified
    if (memoryType) {
      memories = memories.filter((q) => q.eq(q.field("memoryType"), memoryType));
    }

    // Filter by confidence threshold
    memories = memories.filter((q) => q.gte(q.field("confidence"), minConfidence));

    const results = await memories.take(limit);

    // Update access count for retrieved memories
    for (const memory of results) {
      await ctx.db.patch(memory._id, {
        accessCount: memory.accessCount + 1,
        lastAccessed: Date.now(),
      });
    }

    return results;
  },
});

// MARK: - Task Management

export const assignTask = mutation({
  args: {
    taskId: v.string(),
    description: v.string(),
    assignedAgent: v.string(),
    priority: v.union(
      v.literal("low"),
      v.literal("medium"),
      v.literal("high"),
      v.literal("critical")
    ),
    complexity: v.number(),
    estimatedDuration: v.number(),
  },
  handler: async (ctx, { taskId, description, assignedAgent, priority, complexity, estimatedDuration }) => {
    const task = await ctx.db.insert("tasks", {
      taskId,
      description,
      assignedAgent,
      status: "pending",
      priority,
      complexity,
      estimatedDuration,
      actualDuration: undefined,
      createdAt: Date.now(),
      startedAt: undefined,
      completedAt: undefined,
      result: undefined,
      dependencies: [],
    });

    // Update agent workload
    const agent = await ctx.db
      .query("agents")
      .filter((q) => q.eq(q.field("agentId"), assignedAgent))
      .first();

    if (agent) {
      await ctx.db.patch(agent._id, {
        workload: agent.workload + complexity,
        currentTask: description,
        status: "working",
      });
    }

    // Log task assignment
    await ctx.db.insert("events", {
      eventId: `event_${Date.now()}_${Math.random()}`,
      eventType: "task_assigned",
      agentId: assignedAgent,
      swarmId: undefined,
      taskId,
      details: {
        description: `Task assigned: ${description}`,
        metadata: { priority, complexity, estimatedDuration },
      },
      timestamp: Date.now(),
      severity: "info",
    });

    return task;
  },
});

export const completeTask = mutation({
  args: {
    taskId: v.string(),
    result: v.string(),
    actualDuration: v.number(),
  },
  handler: async (ctx, { taskId, result, actualDuration }) => {
    const task = await ctx.db
      .query("tasks")
      .filter((q) => q.eq(q.field("taskId"), taskId))
      .first();

    if (!task) {
      throw new Error(`Task ${taskId} not found`);
    }

    await ctx.db.patch(task._id, {
      status: "completed",
      result,
      actualDuration,
      completedAt: Date.now(),
    });

    // Update agent performance
    const agent = await ctx.db
      .query("agents")
      .filter((q) => q.eq(q.field("agentId"), task.assignedAgent))
      .first();

    if (agent) {
      const newTaskCount = agent.totalTasksCompleted + 1;
      const newAvgDuration = 
        (agent.averageTaskDuration * agent.totalTasksCompleted + actualDuration) / newTaskCount;

      await ctx.db.patch(agent._id, {
        workload: Math.max(0, agent.workload - task.complexity),
        currentTask: undefined,
        status: "ready",
        totalTasksCompleted: newTaskCount,
        averageTaskDuration: newAvgDuration,
        efficiency: Math.min(1.0, agent.efficiency + 0.01), // Slight efficiency boost
      });
    }

    // Log task completion
    await ctx.db.insert("events", {
      eventId: `event_${Date.now()}_${Math.random()}`,
      eventType: "task_completed",
      agentId: task.assignedAgent,
      swarmId: undefined,
      taskId,
      details: {
        description: `Task completed: ${task.description}`,
        metadata: { actualDuration, efficiency: actualDuration <= task.estimatedDuration },
      },
      timestamp: Date.now(),
      severity: "info",
    });

    return task._id;
  },
});

// MARK: - Collective Decision Making

export const createDecision = mutation({
  args: {
    decisionId: v.string(),
    question: v.string(),
    options: v.array(v.object({
      id: v.string(),
      description: v.string(),
    })),
    participatingAgents: v.array(v.string()),
    consensusThreshold: v.number(),
    decisionMethod: v.union(
      v.literal("consensus"),
      v.literal("weighted_voting"),
      v.literal("quorum"),
      v.literal("emergent")
    ),
  },
  handler: async (ctx, { decisionId, question, options, participatingAgents, consensusThreshold, decisionMethod }) => {
    const decision = await ctx.db.insert("decisions", {
      decisionId,
      question,
      options: options.map(opt => ({ ...opt, votes: 0 })),
      participatingAgents,
      votes: [],
      status: "active",
      consensusThreshold,
      consensusReached: false,
      selectedOption: undefined,
      createdAt: Date.now(),
      resolvedAt: undefined,
      decisionMethod,
    });

    return decision;
  },
});

export const castVote = mutation({
  args: {
    decisionId: v.string(),
    agentId: v.string(),
    optionId: v.string(),
    confidence: v.number(),
    reasoning: v.string(),
  },
  handler: async (ctx, { decisionId, agentId, optionId, confidence, reasoning }) => {
    const decision = await ctx.db
      .query("decisions")
      .filter((q) => q.eq(q.field("decisionId"), decisionId))
      .first();

    if (!decision || decision.status !== "active") {
      throw new Error("Decision not found or not active");
    }

    // Add vote
    const newVote = {
      agentId,
      optionId,
      confidence,
      reasoning,
      timestamp: Date.now(),
    };

    const updatedVotes = [...decision.votes, newVote];
    
    // Update option vote count
    const updatedOptions = decision.options.map(option => 
      option.id === optionId 
        ? { ...option, votes: option.votes + 1 }
        : option
    );

    await ctx.db.patch(decision._id, {
      votes: updatedVotes,
      options: updatedOptions,
    });

    // Check for consensus
    const totalVotes = updatedVotes.length;
    const optionVotes = updatedOptions.find(opt => opt.id === optionId)?.votes || 0;
    const consensusReached = (optionVotes / totalVotes) >= decision.consensusThreshold;

    if (consensusReached) {
      await ctx.db.patch(decision._id, {
        status: "completed",
        consensusReached: true,
        selectedOption: optionId,
        resolvedAt: Date.now(),
      });

      // Log decision completion
      await ctx.db.insert("events", {
        eventId: `event_${Date.now()}_${Math.random()}`,
        eventType: "decision_made",
        agentId: undefined,
        swarmId: undefined,
        taskId: undefined,
        details: {
          description: `Decision reached: ${decision.question}`,
          metadata: { selectedOption: optionId, totalVotes, consensusThreshold: decision.consensusThreshold },
        },
        timestamp: Date.now(),
        severity: "info",
      });
    }

    return decision._id;
  },
});

// MARK: - TreeAI Analysis Functions

export const analyzeTreeData = mutation({
  args: {
    analysisId: v.string(),
    treeData: v.object({
      gpsLocation: v.optional(v.object({
        latitude: v.number(),
        longitude: v.number(),
      })),
      measurements: v.any(),
      photoUrls: v.array(v.string()),
      timestamp: v.number(),
    }),
    analyzingAgents: v.array(v.string()),
  },
  handler: async (ctx, { analysisId, treeData, analyzingAgents }) => {
    const analysis = await ctx.db.insert("treeAnalyses", {
      analysisId,
      treeData,
      agentAnalyses: [],
      synthesizedResult: {
        overallHealth: 0,
        recommendations: [],
        riskFactors: [],
        confidence: 0,
      },
      status: "analyzing",
      createdAt: Date.now(),
      completedAt: undefined,
    });

    // Assign analysis tasks to agents
    for (const agentId of analyzingAgents) {
      await ctx.db.insert("tasks", {
        taskId: `analysis_${analysisId}_${agentId}`,
        description: `Analyze tree data for analysis ${analysisId}`,
        assignedAgent: agentId,
        status: "pending",
        priority: "high",
        complexity: 0.7,
        estimatedDuration: 30000, // 30 seconds
        actualDuration: undefined,
        createdAt: Date.now(),
        startedAt: undefined,
        completedAt: undefined,
        result: undefined,
        dependencies: [],
      });
    }

    return analysis;
  },
});

export const submitAgentAnalysis = mutation({
  args: {
    analysisId: v.string(),
    agentId: v.string(),
    healthScore: v.number(),
    recommendations: v.array(v.string()),
    riskFactors: v.array(v.string()),
    confidence: v.number(),
  },
  handler: async (ctx, { analysisId, agentId, healthScore, recommendations, riskFactors, confidence }) => {
    const analysis = await ctx.db
      .query("treeAnalyses")
      .filter((q) => q.eq(q.field("analysisId"), analysisId))
      .first();

    if (!analysis) {
      throw new Error(`Analysis ${analysisId} not found`);
    }

    const newAgentAnalysis = {
      agentId,
      healthScore,
      recommendations,
      riskFactors,
      confidence,
    };

    const updatedAnalyses = [...analysis.agentAnalyses, newAgentAnalysis];

    await ctx.db.patch(analysis._id, {
      agentAnalyses: updatedAnalyses,
    });

    // Check if all agents have submitted
    const totalAgents = new Set([
      ...analysis.agentAnalyses.map(a => a.agentId),
      agentId
    ]).size;

    // If we have enough analyses, trigger synthesis
    if (totalAgents >= 2) {
      // This would trigger autonomous synthesis
      await triggerSynthesis(ctx, analysisId, updatedAnalyses);
    }

    return analysis._id;
  },
});

async function triggerSynthesis(ctx: any, analysisId: string, analyses: any[]) {
  // Calculate synthesized result
  const avgHealth = analyses.reduce((sum, a) => sum + a.healthScore, 0) / analyses.length;
  const allRecommendations = analyses.flatMap(a => a.recommendations);
  const allRiskFactors = analyses.flatMap(a => a.riskFactors);
  const avgConfidence = analyses.reduce((sum, a) => sum + a.confidence, 0) / analyses.length;

  const analysis = await ctx.db
    .query("treeAnalyses")
    .filter((q: any) => q.eq(q.field("analysisId"), analysisId))
    .first();

  if (analysis) {
    await ctx.db.patch(analysis._id, {
      synthesizedResult: {
        overallHealth: avgHealth,
        recommendations: [...new Set(allRecommendations)], // Remove duplicates
        riskFactors: [...new Set(allRiskFactors)],
        confidence: avgConfidence,
      },
      status: "completed",
      completedAt: Date.now(),
    });
  }
}

// MARK: - Query Functions

export const getActiveAgents = query({
  args: {},
  handler: async (ctx) => {
    return await ctx.db
      .query("agents")
      .filter((q) => q.neq(q.field("status"), "error"))
      .collect();
  },
});

export const getSwarmStatus = query({
  args: { swarmId: v.string() },
  handler: async (ctx, { swarmId }) => {
    const swarm = await ctx.db
      .query("swarms")
      .filter((q) => q.eq(q.field("swarmId"), swarmId))
      .first();

    if (!swarm) {
      return null;
    }

    // Get agent details
    const agents = await Promise.all(
      swarm.agents.map(async (agentId) => {
        return await ctx.db
          .query("agents")
          .filter((q) => q.eq(q.field("agentId"), agentId))
          .first();
      })
    );

    return {
      ...swarm,
      agentDetails: agents.filter(Boolean),
    };
  },
});

export const getSystemMetrics = query({
  args: {},
  handler: async (ctx) => {
    const agents = await ctx.db.query("agents").collect();
    const swarms = await ctx.db.query("swarms").collect();
    const memories = await ctx.db.query("collectiveMemory").collect();
    const tasks = await ctx.db.query("tasks").collect();

    const activeAgents = agents.filter(a => a.status !== "error").length;
    const activeSwarms = swarms.filter(s => s.status === "active").length;
    const completedTasks = tasks.filter(t => t.status === "completed").length;
    const totalTasks = tasks.length;

    return {
      totalAgents: agents.length,
      activeAgents,
      totalSwarms: swarms.length,
      activeSwarms,
      totalMemories: memories.length,
      totalTasks,
      completedTasks,
      completionRate: totalTasks > 0 ? completedTasks / totalTasks : 0,
      systemHealth: agents.length > 0 ? activeAgents / agents.length : 1,
    };
  },
});

// MARK: - Autonomous System Functions

export const performAutonomousOptimization = action({
  args: {},
  handler: async (ctx) => {
    // This would be called periodically for autonomous optimization
    const agents = await ctx.runQuery("getActiveAgents");
    const metrics = await ctx.runQuery("getSystemMetrics");

    // Autonomous decision making based on metrics
    if (metrics.systemHealth < 0.7) {
      // System health is low, take corrective action
      console.log("🔄 Autonomous optimization: System health low, optimizing...");
      
      // Find and restart failed agents
      const failedAgents = agents.filter((a: any) => a.status === "error");
      for (const agent of failedAgents) {
        await ctx.runMutation("removeAgent", { agentId: agent.agentId });
        await ctx.runMutation("spawnAgent", {
          agentId: `${agent.role}_${Date.now()}`,
          role: agent.role,
          capabilities: agent.capabilities,
        });
      }
    }

    if (metrics.completionRate > 0.9 && metrics.activeAgents > 6) {
      // High efficiency, can reduce agents
      console.log("🎯 Autonomous optimization: High efficiency, reducing agents...");
    } else if (metrics.completionRate < 0.6 && metrics.activeAgents < 10) {
      // Low efficiency, spawn more agents
      console.log("⚡ Autonomous optimization: Low efficiency, spawning agents...");
    }

    return {
      optimized: true,
      actions: ["health_check", "load_balancing", "efficiency_optimization"],
      timestamp: Date.now(),
    };
  },
});