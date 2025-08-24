import { mutation, query } from "./_generated/server";
import { v } from "convex/values";
import { Doc, Id } from "./_generated/dataModel";

// Store knowledge in collective memory
export const storeMemory = mutation({
  args: {
    memoryType: v.union(
      v.literal("factual"),
      v.literal("procedural"),
      v.literal("episodic"),
      v.literal("semantic"),
      v.literal("meta")
    ),
    scope: v.union(
      v.literal("global"),
      v.literal("swarm"),
      v.literal("agent"),
      v.literal("task")
    ),
    key: v.string(),
    content: v.string(),
    ownerAgent: v.id("agents"),
    ownerSwarm: v.optional(v.id("swarms")),
    accessLevel: v.union(
      v.literal("public"),
      v.literal("swarm"),
      v.literal("private")
    ),
    metadata: v.object({
      source: v.string(),
      confidence: v.number(),
      relevance: v.number(),
      tags: v.array(v.string()),
      context: v.optional(v.string())
    }),
    expiresAt: v.optional(v.number())
  },
  handler: async (ctx, args) => {
    const now = Date.now();

    // Check if memory with this key already exists
    const existing = await ctx.db
      .query("collectiveMemory")
      .withIndex("by_key", (q) => q.eq("key", args.key))
      .first();

    if (existing && existing.ownerAgent !== args.ownerAgent && existing.accessLevel === "private") {
      throw new Error(`Memory key '${args.key}' is already owned by another agent`);
    }

    let memoryId: Id<"collectiveMemory">;

    if (existing) {
      // Update existing memory
      await ctx.db.patch(existing._id, {
        content: args.content,
        metadata: args.metadata,
        updatedAt: now,
        accessedAt: now,
        expiresAt: args.expiresAt
      });
      memoryId = existing._id;
    } else {
      // Create new memory
      memoryId = await ctx.db.insert("collectiveMemory", {
        memoryType: args.memoryType,
        scope: args.scope,
        key: args.key,
        content: args.content,
        metadata: args.metadata,
        ownerAgent: args.ownerAgent,
        ownerSwarm: args.ownerSwarm,
        accessLevel: args.accessLevel,
        createdAt: now,
        updatedAt: now,
        accessedAt: now,
        expiresAt: args.expiresAt,
        accessCount: 0,
        shareCount: 0
      });
    }

    // Log memory storage event
    await ctx.db.insert("events", {
      type: "communication",
      source: "agent",
      sourceId: (await ctx.db.get(args.ownerAgent))?.agentId || "unknown",
      title: "Memory Stored",
      message: `New ${args.memoryType} memory stored: ${args.key}`,
      data: JSON.stringify({
        memoryId,
        key: args.key,
        memoryType: args.memoryType,
        scope: args.scope,
        confidence: args.metadata.confidence,
        tags: args.metadata.tags
      }),
      severity: "info",
      targetAgents: [],
      targetSwarms: args.ownerSwarm ? [args.ownerSwarm] : [],
      broadcast: args.scope === "global",
      processed: false,
      acknowledged: [],
      timestamp: now
    });

    return {
      memoryId,
      stored: true,
      isUpdate: !!existing
    };
  }
});

export const retrieveMemory = mutation({
  args: {
    key: v.string(),
    requestingAgent: v.id("agents")
  },
  handler: async (ctx, args) => {
    const now = Date.now();
    
    const memory = await ctx.db
      .query("collectiveMemory")
      .withIndex("by_key", (q) => q.eq("key", args.key))
      .first();

    if (!memory) {
      return null;
    }

    // Check expiration
    if (memory.expiresAt && memory.expiresAt < now) {
      await ctx.db.delete(memory._id);
      return null;
    }

    // Check access permissions
    const requestingAgentDoc = await ctx.db.get(args.requestingAgent);
    if (!requestingAgentDoc) {
      throw new Error("Requesting agent not found");
    }

    const hasAccess = 
      memory.accessLevel === "public" ||
      memory.ownerAgent === args.requestingAgent ||
      (memory.accessLevel === "swarm" && 
       memory.ownerSwarm && 
       requestingAgentDoc.assignedSwarm === memory.ownerSwarm);

    if (!hasAccess) {
      throw new Error("Access denied to memory");
    }

    // Update access statistics
    await ctx.db.patch(memory._id, {
      accessedAt: now,
      accessCount: memory.accessCount + 1
    });

    // Record access metric
    await ctx.db.insert("metrics", {
      metricType: "communication_latency",
      entityId: requestingAgentDoc.agentId,
      entityType: "agent",
      value: 1,
      unit: "access",
      context: `Memory access: ${args.key}`,
      aggregationType: "count",
      timestamp: now,
      collectedAt: now
    });

    return {
      ...memory,
      accessGranted: true,
      accessedAt: now
    };
  }
});

export const shareMemory = mutation({
  args: {
    memoryKey: v.string(),
    sharingAgent: v.id("agents"),
    targetAgents: v.array(v.id("agents")),
    targetSwarms: v.optional(v.array(v.id("swarms"))),
    message: v.optional(v.string())
  },
  handler: async (ctx, args) => {
    const now = Date.now();
    
    const memory = await ctx.db
      .query("collectiveMemory")
      .withIndex("by_key", (q) => q.eq("key", args.memoryKey))
      .first();

    if (!memory) {
      throw new Error("Memory not found");
    }

    const sharingAgentDoc = await ctx.db.get(args.sharingAgent);
    if (!sharingAgentDoc) {
      throw new Error("Sharing agent not found");
    }

    // Check if sharing agent has access
    const hasAccess = 
      memory.accessLevel === "public" ||
      memory.ownerAgent === args.sharingAgent ||
      (memory.accessLevel === "swarm" && 
       memory.ownerSwarm && 
       sharingAgentDoc.assignedSwarm === memory.ownerSwarm);

    if (!hasAccess) {
      throw new Error("Sharing agent does not have access to this memory");
    }

    // Update share count
    await ctx.db.patch(memory._id, {
      shareCount: memory.shareCount + 1
    });

    // Create sharing event
    await ctx.db.insert("events", {
      type: "communication",
      source: "agent",
      sourceId: sharingAgentDoc.agentId,
      title: "Memory Shared",
      message: args.message || `Shared memory: ${args.memoryKey}`,
      data: JSON.stringify({
        memoryKey: args.memoryKey,
        memoryType: memory.memoryType,
        targetAgentCount: args.targetAgents.length,
        targetSwarmCount: args.targetSwarms?.length || 0,
        confidence: memory.metadata.confidence,
        tags: memory.metadata.tags
      }),
      severity: "info",
      targetAgents: args.targetAgents,
      targetSwarms: args.targetSwarms || [],
      broadcast: false,
      processed: false,
      acknowledged: [],
      timestamp: now
    });

    return {
      shared: true,
      shareCount: memory.shareCount + 1,
      targetCount: args.targetAgents.length + (args.targetSwarms?.length || 0)
    };
  }
});

export const searchMemories = query({
  args: {
    searchQuery: v.string(),
    memoryType: v.optional(v.union(
      v.literal("factual"),
      v.literal("procedural"),
      v.literal("episodic"),
      v.literal("semantic"),
      v.literal("meta")
    )),
    scope: v.optional(v.union(
      v.literal("global"),
      v.literal("swarm"),
      v.literal("agent"),
      v.literal("task")
    )),
    requestingAgent: v.id("agents"),
    tags: v.optional(v.array(v.string())),
    minConfidence: v.optional(v.number()),
    limit: v.optional(v.number())
  },
  handler: async (ctx, args) => {
    const now = Date.now();
    const limit = args.limit || 50;
    
    const requestingAgentDoc = await ctx.db.get(args.requestingAgent);
    if (!requestingAgentDoc) {
      return [];
    }

    // Build query
    let query = ctx.db.query("collectiveMemory");

    // Apply type and scope filters
    if (args.memoryType && args.scope) {
      query = query.withIndex("by_type_and_scope", (q) => 
        q.eq("memoryType", args.memoryType).eq("scope", args.scope)
      );
    } else if (args.memoryType) {
      query = query.filter((q) => q.eq(q.field("memoryType"), args.memoryType));
    } else if (args.scope) {
      query = query.filter((q) => q.eq(q.field("scope"), args.scope));
    }

    // Get all memories and filter
    const allMemories = await query.collect();
    
    const accessibleMemories = allMemories.filter(memory => {
      // Check expiration
      if (memory.expiresAt && memory.expiresAt < now) {
        return false;
      }

      // Check access permissions
      const hasAccess = 
        memory.accessLevel === "public" ||
        memory.ownerAgent === args.requestingAgent ||
        (memory.accessLevel === "swarm" && 
         memory.ownerSwarm && 
         requestingAgentDoc.assignedSwarm === memory.ownerSwarm);

      return hasAccess;
    });

    // Apply content and metadata filters
    const filteredMemories = accessibleMemories.filter(memory => {
      // Text search in content and key
      const searchLower = args.searchQuery.toLowerCase();
      const matchesText = 
        memory.content.toLowerCase().includes(searchLower) ||
        memory.key.toLowerCase().includes(searchLower) ||
        memory.metadata.context?.toLowerCase().includes(searchLower);

      if (!matchesText) return false;

      // Tag filter
      if (args.tags && args.tags.length > 0) {
        const hasMatchingTag = args.tags.some(tag => 
          memory.metadata.tags.includes(tag)
        );
        if (!hasMatchingTag) return false;
      }

      // Confidence filter
      if (args.minConfidence && memory.metadata.confidence < args.minConfidence) {
        return false;
      }

      return true;
    });

    // Sort by relevance and confidence
    const sortedMemories = filteredMemories
      .sort((a, b) => {
        // Primary sort: relevance score
        const relevanceDiff = b.metadata.relevance - a.metadata.relevance;
        if (relevanceDiff !== 0) return relevanceDiff;
        
        // Secondary sort: confidence
        const confidenceDiff = b.metadata.confidence - a.metadata.confidence;
        if (confidenceDiff !== 0) return confidenceDiff;
        
        // Tertiary sort: recency
        return b.updatedAt - a.updatedAt;
      })
      .slice(0, limit);

    return sortedMemories.map(memory => ({
      ...memory,
      relevanceScore: calculateRelevanceScore(memory, args.searchQuery, args.tags)
    }));
  }
});

export const getMemoriesByAgent = query({
  args: {
    ownerAgent: v.id("agents"),
    includeShared: v.optional(v.boolean())
  },
  handler: async (ctx, args) => {
    const agent = await ctx.db.get(args.ownerAgent);
    if (!agent) return [];

    let memories = await ctx.db
      .query("collectiveMemory")
      .withIndex("by_owner_agent", (q) => q.eq("ownerAgent", args.ownerAgent))
      .collect();

    if (args.includeShared && agent.assignedSwarm) {
      const sharedMemories = await ctx.db
        .query("collectiveMemory")
        .withIndex("by_owner_swarm", (q) => q.eq("ownerSwarm", agent.assignedSwarm))
        .filter((q) => q.neq(q.field("ownerAgent"), args.ownerAgent))
        .collect();
      
      memories = [...memories, ...sharedMemories];
    }

    // Filter expired memories
    const now = Date.now();
    return memories.filter(memory => 
      !memory.expiresAt || memory.expiresAt > now
    );
  }
});

export const getMemoriesBySwarm = query({
  args: {
    swarmId: v.id("swarms"),
    requestingAgent: v.id("agents")
  },
  handler: async (ctx, args) => {
    const requestingAgentDoc = await ctx.db.get(args.requestingAgent);
    if (!requestingAgentDoc || requestingAgentDoc.assignedSwarm !== args.swarmId) {
      throw new Error("Access denied: agent not in specified swarm");
    }

    const memories = await ctx.db
      .query("collectiveMemory")
      .withIndex("by_owner_swarm", (q) => q.eq("ownerSwarm", args.swarmId))
      .collect();

    // Filter expired memories and check access levels
    const now = Date.now();
    return memories.filter(memory => {
      if (memory.expiresAt && memory.expiresAt < now) {
        return false;
      }
      
      return memory.accessLevel === "public" || 
             memory.accessLevel === "swarm" ||
             memory.ownerAgent === args.requestingAgent;
    });
  }
});

export const cleanupExpiredMemories = mutation({
  args: {},
  handler: async (ctx) => {
    const now = Date.now();
    
    const expiredMemories = await ctx.db
      .query("collectiveMemory")
      .withIndex("by_expires_at")
      .filter((q) => q.lt(q.field("expiresAt"), now))
      .collect();

    let deletedCount = 0;
    for (const memory of expiredMemories) {
      await ctx.db.delete(memory._id);
      deletedCount++;
    }

    if (deletedCount > 0) {
      await ctx.db.insert("events", {
        type: "system",
        source: "system",
        sourceId: "memory_cleaner",
        title: "Memory Cleanup",
        message: `Cleaned up ${deletedCount} expired memories`,
        data: JSON.stringify({ deletedCount }),
        severity: "info",
        targetAgents: [],
        targetSwarms: [],
        broadcast: false,
        processed: true,
        acknowledged: [],
        timestamp: now
      });
    }

    return {
      deletedCount,
      cleanedAt: now
    };
  }
});

export const getMemoryStats = query({
  args: {
    swarmId: v.optional(v.id("swarms")),
    agentId: v.optional(v.id("agents"))
  },
  handler: async (ctx, args) => {
    let query = ctx.db.query("collectiveMemory");

    if (args.swarmId) {
      query = query.withIndex("by_owner_swarm", (q) => q.eq("ownerSwarm", args.swarmId));
    } else if (args.agentId) {
      query = query.withIndex("by_owner_agent", (q) => q.eq("ownerAgent", args.agentId));
    }

    const memories = await query.collect();
    const now = Date.now();
    const activeMemories = memories.filter(m => !m.expiresAt || m.expiresAt > now);

    const stats = {
      total: activeMemories.length,
      byType: {} as Record<string, number>,
      byScope: {} as Record<string, number>,
      byAccessLevel: {} as Record<string, number>,
      avgConfidence: 0,
      avgRelevance: 0,
      totalAccesses: 0,
      totalShares: 0,
      oldestMemory: 0,
      newestMemory: 0
    };

    if (activeMemories.length === 0) return stats;

    // Calculate statistics
    let confidenceSum = 0;
    let relevanceSum = 0;
    let oldestTime = now;
    let newestTime = 0;

    for (const memory of activeMemories) {
      // Count by type
      stats.byType[memory.memoryType] = (stats.byType[memory.memoryType] || 0) + 1;
      
      // Count by scope
      stats.byScope[memory.scope] = (stats.byScope[memory.scope] || 0) + 1;
      
      // Count by access level
      stats.byAccessLevel[memory.accessLevel] = (stats.byAccessLevel[memory.accessLevel] || 0) + 1;
      
      // Accumulate metrics
      confidenceSum += memory.metadata.confidence;
      relevanceSum += memory.metadata.relevance;
      stats.totalAccesses += memory.accessCount;
      stats.totalShares += memory.shareCount;
      
      // Track age
      if (memory.createdAt < oldestTime) oldestTime = memory.createdAt;
      if (memory.createdAt > newestTime) newestTime = memory.createdAt;
    }

    stats.avgConfidence = confidenceSum / activeMemories.length;
    stats.avgRelevance = relevanceSum / activeMemories.length;
    stats.oldestMemory = now - oldestTime;
    stats.newestMemory = now - newestTime;

    return stats;
  }
});

// Helper function for relevance scoring
function calculateRelevanceScore(
  memory: Doc<"collectiveMemory">, 
  searchQuery: string, 
  tags?: string[]
): number {
  let score = memory.metadata.relevance * 0.4 + memory.metadata.confidence * 0.3;
  
  // Boost score for exact keyword matches
  const queryWords = searchQuery.toLowerCase().split(' ');
  const contentWords = memory.content.toLowerCase().split(' ');
  const matchingWords = queryWords.filter(word => 
    contentWords.some(contentWord => contentWord.includes(word))
  );
  score += (matchingWords.length / queryWords.length) * 0.2;
  
  // Boost score for tag matches
  if (tags && tags.length > 0) {
    const matchingTags = tags.filter(tag => 
      memory.metadata.tags.includes(tag)
    );
    score += (matchingTags.length / tags.length) * 0.1;
  }
  
  return Math.min(1.0, score);
}