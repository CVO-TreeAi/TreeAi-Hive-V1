import { defineSchema, defineTable } from "convex/server";
import { v } from "convex/values";

export default defineSchema({
  // Agent Management
  agents: defineTable({
    agentId: v.string(),
    role: v.union(
      v.literal("coordinator"),
      v.literal("analyzer"), 
      v.literal("processor"),
      v.literal("synthesizer"),
      v.literal("specialist"),
      v.literal("optimizer")
    ),
    status: v.union(
      v.literal("initializing"),
      v.literal("ready"),
      v.literal("working"),
      v.literal("error"),
      v.literal("optimizing")
    ),
    efficiency: v.number(),
    currentTask: v.optional(v.string()),
    spawnedAt: v.number(),
    lastHeartbeat: v.number(),
    capabilities: v.array(v.string()),
    workload: v.number(),
    totalTasksCompleted: v.number(),
    averageTaskDuration: v.number(),
  })
  .index("by_role", ["role"])
  .index("by_status", ["status"])
  .index("by_efficiency", ["efficiency"]),

  // Swarm Coordination
  swarms: defineTable({
    swarmId: v.string(),
    topology: v.union(
      v.literal("hierarchical"),
      v.literal("mesh"), 
      v.literal("collective"),
      v.literal("adaptive")
    ),
    agents: v.array(v.string()),
    status: v.union(
      v.literal("active"),
      v.literal("inactive"),
      v.literal("optimizing"),
      v.literal("dissolved")
    ),
    efficiency: v.number(),
    createdAt: v.number(),
    lastOptimized: v.number(),
    totalTasks: v.number(),
    completedTasks: v.number(),
    currentObjective: v.optional(v.string()),
  })
  .index("by_status", ["status"])
  .index("by_efficiency", ["efficiency"]),

  // Collective Memory
  collectiveMemory: defineTable({
    memoryId: v.string(),
    content: v.string(),
    memoryType: v.union(
      v.literal("working"),
      v.literal("episodic"),
      v.literal("semantic"), 
      v.literal("collective")
    ),
    confidence: v.number(),
    timestamp: v.number(),
    contributors: v.array(v.string()),
    accessCount: v.number(),
    lastAccessed: v.number(),
    relevanceScore: v.number(),
    tags: v.array(v.string()),
    relatedMemories: v.array(v.string()),
  })
  .index("by_type", ["memoryType"])
  .index("by_confidence", ["confidence"])
  .index("by_relevance", ["relevanceScore"])
  .searchIndex("search_content", {
    searchField: "content",
    filterFields: ["memoryType", "confidence"]
  }),

  // Task Management
  tasks: defineTable({
    taskId: v.string(),
    description: v.string(),
    assignedAgent: v.string(),
    status: v.union(
      v.literal("pending"),
      v.literal("in_progress"),
      v.literal("completed"),
      v.literal("failed")
    ),
    priority: v.union(
      v.literal("low"),
      v.literal("medium"),
      v.literal("high"),
      v.literal("critical")
    ),
    complexity: v.number(),
    estimatedDuration: v.number(),
    actualDuration: v.optional(v.number()),
    createdAt: v.number(),
    startedAt: v.optional(v.number()),
    completedAt: v.optional(v.number()),
    result: v.optional(v.string()),
    dependencies: v.array(v.string()),
  })
  .index("by_status", ["status"])
  .index("by_priority", ["priority"])
  .index("by_agent", ["assignedAgent"]),

  // Collective Decisions
  decisions: defineTable({
    decisionId: v.string(),
    question: v.string(),
    options: v.array(v.object({
      id: v.string(),
      description: v.string(),
      votes: v.number(),
    })),
    participatingAgents: v.array(v.string()),
    votes: v.array(v.object({
      agentId: v.string(),
      optionId: v.string(),
      confidence: v.number(),
      reasoning: v.string(),
      timestamp: v.number(),
    })),
    status: v.union(
      v.literal("active"),
      v.literal("completed"),
      v.literal("timeout")
    ),
    consensusThreshold: v.number(),
    consensusReached: v.boolean(),
    selectedOption: v.optional(v.string()),
    createdAt: v.number(),
    resolvedAt: v.optional(v.number()),
    decisionMethod: v.union(
      v.literal("consensus"),
      v.literal("weighted_voting"),
      v.literal("quorum"),
      v.literal("emergent")
    ),
  })
  .index("by_status", ["status"])
  .index("by_creation", ["createdAt"]),

  // System Events & Monitoring
  events: defineTable({
    eventId: v.string(),
    eventType: v.union(
      v.literal("agent_spawned"),
      v.literal("agent_terminated"),
      v.literal("task_assigned"),
      v.literal("task_completed"),
      v.literal("swarm_created"),
      v.literal("swarm_optimized"),
      v.literal("decision_made"),
      v.literal("memory_stored"),
      v.literal("system_optimized")
    ),
    agentId: v.optional(v.string()),
    swarmId: v.optional(v.string()),
    taskId: v.optional(v.string()),
    details: v.object({
      description: v.string(),
      metadata: v.optional(v.any()),
    }),
    timestamp: v.number(),
    severity: v.union(
      v.literal("info"),
      v.literal("warning"), 
      v.literal("error"),
      v.literal("critical")
    ),
  })
  .index("by_type", ["eventType"])
  .index("by_timestamp", ["timestamp"])
  .index("by_severity", ["severity"]),

  // Performance Metrics
  metrics: defineTable({
    metricId: v.string(),
    metricType: v.union(
      v.literal("agent_efficiency"),
      v.literal("swarm_performance"),
      v.literal("task_completion_rate"),
      v.literal("memory_usage"),
      v.literal("coordination_latency"),
      v.literal("decision_accuracy")
    ),
    value: v.number(),
    timestamp: v.number(),
    agentId: v.optional(v.string()),
    swarmId: v.optional(v.string()),
    context: v.optional(v.object({
      tags: v.array(v.string()),
      metadata: v.any(),
    })),
  })
  .index("by_type", ["metricType"])
  .index("by_timestamp", ["timestamp"])
  .index("by_agent", ["agentId"]),

  // TreeAI Specific Data
  treeAnalyses: defineTable({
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
    agentAnalyses: v.array(v.object({
      agentId: v.string(),
      healthScore: v.number(),
      recommendations: v.array(v.string()),
      riskFactors: v.array(v.string()),
      confidence: v.number(),
    })),
    synthesizedResult: v.object({
      overallHealth: v.number(),
      recommendations: v.array(v.string()),
      riskFactors: v.array(v.string()),
      confidence: v.number(),
    }),
    status: v.union(
      v.literal("analyzing"),
      v.literal("completed"),
      v.literal("failed")
    ),
    createdAt: v.number(),
    completedAt: v.optional(v.number()),
  })
  .index("by_status", ["status"])
  .index("by_timestamp", ["createdAt"]),
});