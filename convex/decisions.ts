import { mutation, query } from "./_generated/server";
import { v } from "convex/values";
import { Doc, Id } from "./_generated/dataModel";

// Create a new decision proposal
export const proposeDecision = mutation({
  args: {
    title: v.string(),
    description: v.string(),
    type: v.union(
      v.literal("consensus"),
      v.literal("majority"),
      v.literal("weighted"),
      v.literal("hierarchical"),
      v.literal("automated")
    ),
    initiatorAgent: v.id("agents"),
    affectedSwarm: v.optional(v.id("swarms")),
    options: v.array(v.object({
      id: v.string(),
      title: v.string(),
      description: v.string(),
      impact: v.union(v.literal("low"), v.literal("medium"), v.literal("high")),
      cost: v.number(),
      risk: v.number()
    })),
    requiredConsensus: v.optional(v.number()),
    votingDeadline: v.optional(v.number())
  },
  handler: async (ctx, args) => {
    const now = Date.now();

    // Verify initiator agent exists
    const initiatorAgent = await ctx.db.get(args.initiatorAgent);
    if (!initiatorAgent) {
      throw new Error("Initiator agent not found");
    }

    // Verify affected swarm exists if specified
    let affectedSwarm: Doc<"swarms"> | null = null;
    if (args.affectedSwarm) {
      affectedSwarm = await ctx.db.get(args.affectedSwarm);
      if (!affectedSwarm) {
        throw new Error("Affected swarm not found");
      }
    }

    // Validate options
    if (args.options.length < 2) {
      throw new Error("Decision must have at least 2 options");
    }

    // Create decision
    const decisionId = await ctx.db.insert("decisions", {
      title: args.title,
      description: args.description,
      type: args.type,
      status: "proposed",
      initiatorAgent: args.initiatorAgent,
      affectedSwarm: args.affectedSwarm,
      options: args.options,
      votes: [],
      requiredConsensus: args.requiredConsensus || 0.6,
      currentConsensus: 0,
      proposedAt: now,
      votingDeadline: args.votingDeadline
    });

    // Get eligible voters
    const eligibleVoters = await getEligibleVoters(ctx, args.affectedSwarm, args.initiatorAgent);

    // Log decision proposal event
    await ctx.db.insert("events", {
      type: "decision_proposed",
      source: "agent",
      sourceId: initiatorAgent.agentId,
      title: "Decision Proposed",
      message: `${initiatorAgent.name} proposed decision: ${args.title}`,
      data: JSON.stringify({
        decisionId,
        title: args.title,
        type: args.type,
        optionCount: args.options.length,
        eligibleVoters: eligibleVoters.length,
        requiredConsensus: args.requiredConsensus || 0.6,
        deadline: args.votingDeadline
      }),
      severity: "info",
      targetAgents: eligibleVoters.map(v => v._id),
      targetSwarms: args.affectedSwarm ? [args.affectedSwarm] : [],
      broadcast: false,
      processed: false,
      acknowledged: [],
      timestamp: now
    });

    // Auto-start voting if not automated
    if (args.type !== "automated") {
      await ctx.db.patch(decisionId, { status: "voting" });
    }

    return {
      decisionId,
      status: args.type === "automated" ? "proposed" : "voting",
      eligibleVoters: eligibleVoters.length,
      proposedAt: now
    };
  }
});

// Cast a vote on a decision
export const castVote = mutation({
  args: {
    decisionId: v.id("decisions"),
    agentId: v.id("agents"),
    optionId: v.string(),
    reasoning: v.optional(v.string())
  },
  handler: async (ctx, args) => {
    const now = Date.now();

    const decision = await ctx.db.get(args.decisionId);
    if (!decision) {
      throw new Error("Decision not found");
    }

    const agent = await ctx.db.get(args.agentId);
    if (!agent) {
      throw new Error("Agent not found");
    }

    // Validate decision state
    if (decision.status !== "voting") {
      throw new Error(`Cannot vote on decision with status: ${decision.status}`);
    }

    // Check voting deadline
    if (decision.votingDeadline && now > decision.votingDeadline) {
      throw new Error("Voting deadline has passed");
    }

    // Validate option exists
    const option = decision.options.find(opt => opt.id === args.optionId);
    if (!option) {
      throw new Error("Invalid option ID");
    }

    // Check if agent is eligible to vote
    const eligibleVoters = await getEligibleVoters(ctx, decision.affectedSwarm, decision.initiatorAgent);
    const isEligible = eligibleVoters.some(voter => voter._id === args.agentId);
    
    if (!isEligible) {
      throw new Error("Agent is not eligible to vote on this decision");
    }

    // Check if agent has already voted
    const existingVote = decision.votes.find(vote => vote.agentId === args.agentId);
    
    let updatedVotes = decision.votes;
    const voteWeight = calculateVoteWeight(agent, decision.type);

    if (existingVote) {
      // Update existing vote
      updatedVotes = decision.votes.map(vote => 
        vote.agentId === args.agentId 
          ? { ...vote, optionId: args.optionId, reasoning: args.reasoning, timestamp: now }
          : vote
      );
    } else {
      // Add new vote
      updatedVotes = [
        ...decision.votes,
        {
          agentId: args.agentId,
          optionId: args.optionId,
          weight: voteWeight,
          reasoning: args.reasoning,
          timestamp: now
        }
      ];
    }

    // Calculate current consensus
    const currentConsensus = calculateConsensus(updatedVotes, decision.options, eligibleVoters.length);

    // Update decision with new vote
    await ctx.db.patch(args.decisionId, {
      votes: updatedVotes,
      currentConsensus
    });

    // Log vote cast event
    await ctx.db.insert("events", {
      type: "communication",
      source: "agent",
      sourceId: agent.agentId,
      title: "Vote Cast",
      message: `${agent.name} voted for option: ${option.title}`,
      data: JSON.stringify({
        decisionId: args.decisionId,
        decisionTitle: decision.title,
        optionId: args.optionId,
        optionTitle: option.title,
        voteWeight,
        currentConsensus,
        totalVotes: updatedVotes.length
      }),
      severity: "info",
      targetAgents: decision.affectedSwarm ? [] : [decision.initiatorAgent],
      targetSwarms: decision.affectedSwarm ? [decision.affectedSwarm] : [],
      broadcast: false,
      processed: false,
      acknowledged: [],
      timestamp: now
    });

    // Check if consensus reached
    if (currentConsensus >= decision.requiredConsensus) {
      await finalizeDecision(ctx, args.decisionId, currentConsensus);
    }

    return {
      voted: true,
      optionId: args.optionId,
      voteWeight,
      currentConsensus,
      totalVotes: updatedVotes.length,
      consensusReached: currentConsensus >= decision.requiredConsensus
    };
  }
});

// Finalize a decision when consensus is reached
const finalizeDecision = async (ctx: any, decisionId: Id<"decisions">, finalConsensus: number) => {
  const now = Date.now();
  const decision = await ctx.db.get(decisionId);
  
  if (!decision) return;

  // Determine winning option
  const optionVotes: Record<string, { count: number, totalWeight: number }> = {};
  
  decision.options.forEach(option => {
    optionVotes[option.id] = { count: 0, totalWeight: 0 };
  });

  decision.votes.forEach(vote => {
    if (optionVotes[vote.optionId]) {
      optionVotes[vote.optionId].count += 1;
      optionVotes[vote.optionId].totalWeight += vote.weight;
    }
  });

  // Find winning option (by weight)
  const winningOptionId = Object.entries(optionVotes)
    .sort(([,a], [,b]) => b.totalWeight - a.totalWeight)[0][0];
  
  const winningOption = decision.options.find(opt => opt.id === winningOptionId);

  // Update decision status
  await ctx.db.patch(decisionId, {
    status: "approved",
    selectedOption: winningOptionId,
    currentConsensus: finalConsensus,
    decidedAt: now
  });

  // Log consensus reached event
  await ctx.db.insert("events", {
    type: "consensus_reached",
    source: "system",
    sourceId: "decision_engine",
    title: "Consensus Reached",
    message: `Decision '${decision.title}' approved: ${winningOption?.title}`,
    data: JSON.stringify({
      decisionId,
      decisionTitle: decision.title,
      selectedOption: winningOptionId,
      selectedOptionTitle: winningOption?.title,
      finalConsensus,
      totalVotes: decision.votes.length,
      voteDistribution: optionVotes
    }),
    severity: "info",
    targetAgents: decision.votes.map(v => v.agentId),
    targetSwarms: decision.affectedSwarm ? [decision.affectedSwarm] : [],
    broadcast: false,
    processed: false,
    acknowledged: [],
    timestamp: now
  });
};

// Implement a decision
export const implementDecision = mutation({
  args: {
    decisionId: v.id("decisions"),
    implementingAgent: v.id("agents"),
    implementationPlan: v.string(),
    outcome: v.optional(v.string())
  },
  handler: async (ctx, args) => {
    const now = Date.now();

    const decision = await ctx.db.get(args.decisionId);
    if (!decision) {
      throw new Error("Decision not found");
    }

    const agent = await ctx.db.get(args.implementingAgent);
    if (!agent) {
      throw new Error("Implementing agent not found");
    }

    if (decision.status !== "approved") {
      throw new Error(`Cannot implement decision with status: ${decision.status}`);
    }

    // Update decision with implementation details
    await ctx.db.patch(args.decisionId, {
      status: "implemented",
      implementationPlan: args.implementationPlan,
      outcome: args.outcome,
      implementedAt: now
    });

    // Log implementation event
    await ctx.db.insert("events", {
      type: "communication",
      source: "agent",
      sourceId: agent.agentId,
      title: "Decision Implemented",
      message: `${agent.name} implemented decision: ${decision.title}`,
      data: JSON.stringify({
        decisionId: args.decisionId,
        decisionTitle: decision.title,
        implementingAgent: agent.name,
        implementationPlan: args.implementationPlan,
        outcome: args.outcome
      }),
      severity: "info",
      targetAgents: decision.votes.map(v => v.agentId),
      targetSwarms: decision.affectedSwarm ? [decision.affectedSwarm] : [],
      broadcast: false,
      processed: false,
      acknowledged: [],
      timestamp: now
    });

    return {
      implemented: true,
      implementedAt: now,
      implementedBy: agent.name
    };
  }
});

// Cancel a decision
export const cancelDecision = mutation({
  args: {
    decisionId: v.id("decisions"),
    cancellingAgent: v.id("agents"),
    reason: v.string()
  },
  handler: async (ctx, args) => {
    const now = Date.now();

    const decision = await ctx.db.get(args.decisionId);
    if (!decision) {
      throw new Error("Decision not found");
    }

    const agent = await ctx.db.get(args.cancellingAgent);
    if (!agent) {
      throw new Error("Cancelling agent not found");
    }

    // Only initiator or coordinator can cancel
    const canCancel = decision.initiatorAgent === args.cancellingAgent ||
      (decision.affectedSwarm && 
       await isSwarmCoordinator(ctx, args.cancellingAgent, decision.affectedSwarm));

    if (!canCancel) {
      throw new Error("Agent is not authorized to cancel this decision");
    }

    if (decision.status === "implemented") {
      throw new Error("Cannot cancel implemented decision");
    }

    // Update decision status
    await ctx.db.patch(args.decisionId, {
      status: "cancelled",
      outcome: `Cancelled: ${args.reason}`
    });

    // Log cancellation event
    await ctx.db.insert("events", {
      type: "communication",
      source: "agent",
      sourceId: agent.agentId,
      title: "Decision Cancelled",
      message: `${agent.name} cancelled decision: ${decision.title} - ${args.reason}`,
      data: JSON.stringify({
        decisionId: args.decisionId,
        decisionTitle: decision.title,
        cancellingAgent: agent.name,
        reason: args.reason,
        votesAtCancellation: decision.votes.length
      }),
      severity: "warning",
      targetAgents: decision.votes.map(v => v.agentId),
      targetSwarms: decision.affectedSwarm ? [decision.affectedSwarm] : [],
      broadcast: false,
      processed: false,
      acknowledged: [],
      timestamp: now
    });

    return {
      cancelled: true,
      reason: args.reason,
      cancelledAt: now
    };
  }
});

// Query functions for decision management
export const getDecision = query({
  args: { decisionId: v.id("decisions") },
  handler: async (ctx, args) => {
    const decision = await ctx.db.get(args.decisionId);
    if (!decision) return null;

    // Get vote details with agent names
    const voteDetails = await Promise.all(
      decision.votes.map(async (vote) => {
        const agent = await ctx.db.get(vote.agentId);
        return {
          ...vote,
          agentName: agent?.name || "Unknown",
          agentType: agent?.type
        };
      })
    );

    return {
      ...decision,
      votes: voteDetails
    };
  }
});

export const getActiveDecisions = query({
  args: {
    swarmId: v.optional(v.id("swarms")),
    agentId: v.optional(v.id("agents"))
  },
  handler: async (ctx, args) => {
    let decisions = await ctx.db
      .query("decisions")
      .withIndex("by_status", (q) => q.eq("status", "voting"))
      .collect();

    // Filter by swarm if specified
    if (args.swarmId) {
      decisions = decisions.filter(d => d.affectedSwarm === args.swarmId);
    }

    // Filter by eligible agent if specified
    if (args.agentId) {
      const eligibleDecisions = [];
      for (const decision of decisions) {
        const eligibleVoters = await getEligibleVoters(ctx, decision.affectedSwarm, decision.initiatorAgent);
        const isEligible = eligibleVoters.some(voter => voter._id === args.agentId);
        if (isEligible) {
          eligibleDecisions.push(decision);
        }
      }
      decisions = eligibleDecisions;
    }

    return decisions;
  }
});

export const getDecisionHistory = query({
  args: {
    swarmId: v.optional(v.id("swarms")),
    agentId: v.optional(v.id("agents")),
    limit: v.optional(v.number())
  },
  handler: async (ctx, args) => {
    const limit = args.limit || 50;

    let decisions = await ctx.db
      .query("decisions")
      .withIndex("by_proposed_at")
      .order("desc")
      .take(limit * 2); // Take extra to account for filtering

    // Filter by swarm if specified
    if (args.swarmId) {
      decisions = decisions.filter(d => d.affectedSwarm === args.swarmId);
    }

    // Filter by agent involvement if specified
    if (args.agentId) {
      decisions = decisions.filter(d => 
        d.initiatorAgent === args.agentId ||
        d.votes.some(v => v.agentId === args.agentId)
      );
    }

    return decisions.slice(0, limit);
  }
});

export const getConsensusStats = query({
  args: {
    swarmId: v.optional(v.id("swarms")),
    timeWindow: v.optional(v.number()) // minutes
  },
  handler: async (ctx, args) => {
    const now = Date.now();
    const timeWindow = args.timeWindow || 24 * 60; // 24 hours default
    const since = now - (timeWindow * 60 * 1000);

    let decisions = await ctx.db
      .query("decisions")
      .withIndex("by_proposed_at")
      .filter((q) => q.gte(q.field("proposedAt"), since))
      .collect();

    if (args.swarmId) {
      decisions = decisions.filter(d => d.affectedSwarm === args.swarmId);
    }

    const stats = {
      total: decisions.length,
      proposed: decisions.filter(d => d.status === "proposed").length,
      voting: decisions.filter(d => d.status === "voting").length,
      approved: decisions.filter(d => d.status === "approved").length,
      implemented: decisions.filter(d => d.status === "implemented").length,
      rejected: decisions.filter(d => d.status === "rejected").length,
      cancelled: decisions.filter(d => d.status === "cancelled").length,
      avgConsensusTime: 0,
      avgImplementationTime: 0,
      consensusRate: 0,
      implementationRate: 0
    };

    const completedDecisions = decisions.filter(d => d.decidedAt);
    if (completedDecisions.length > 0) {
      stats.avgConsensusTime = completedDecisions.reduce((sum, d) => 
        sum + (d.decidedAt! - d.proposedAt), 0
      ) / completedDecisions.length;
    }

    const implementedDecisions = decisions.filter(d => d.implementedAt && d.decidedAt);
    if (implementedDecisions.length > 0) {
      stats.avgImplementationTime = implementedDecisions.reduce((sum, d) => 
        sum + (d.implementedAt! - d.decidedAt!), 0
      ) / implementedDecisions.length;
    }

    stats.consensusRate = stats.total > 0 ? (stats.approved + stats.implemented) / stats.total : 0;
    stats.implementationRate = stats.approved > 0 ? stats.implemented / stats.approved : 0;

    return stats;
  }
});

// Helper functions
async function getEligibleVoters(ctx: any, swarmId?: Id<"swarms">, initiatorId?: Id<"agents">): Promise<Doc<"agents">[]> {
  if (swarmId) {
    // Get all active agents in the swarm
    return await ctx.db
      .query("agents")
      .withIndex("by_swarm", (q) => q.eq("assignedSwarm", swarmId))
      .filter((q) => q.eq(q.field("status"), "active"))
      .collect();
  } else if (initiatorId) {
    // Get the initiator agent only for non-swarm decisions
    const initiator = await ctx.db.get(initiatorId);
    return initiator ? [initiator] : [];
  }
  
  return [];
}

function calculateVoteWeight(agent: Doc<"agents">, decisionType: string): number {
  switch (decisionType) {
    case "hierarchical":
      // Coordinators get more weight
      return agent.type === "coordinator" ? 2.0 : 1.0;
    
    case "weighted":
      // Weight based on health score and experience
      const healthWeight = agent.healthScore / 100;
      const experienceWeight = Math.min(1.0, agent.tasksCompleted / 100);
      return (healthWeight * 0.6) + (experienceWeight * 0.4);
    
    case "majority":
    case "consensus":
    default:
      return 1.0;
  }
}

function calculateConsensus(
  votes: Array<{agentId: Id<"agents">, optionId: string, weight: number, reasoning?: string, timestamp: number}>,
  options: Array<{id: string, title: string, description: string, impact: string, cost: number, risk: number}>,
  totalEligibleVoters: number
): number {
  if (votes.length === 0 || totalEligibleVoters === 0) return 0;

  // Calculate vote distribution by weight
  const optionWeights: Record<string, number> = {};
  let totalWeight = 0;

  options.forEach(option => {
    optionWeights[option.id] = 0;
  });

  votes.forEach(vote => {
    if (optionWeights[vote.optionId] !== undefined) {
      optionWeights[vote.optionId] += vote.weight;
      totalWeight += vote.weight;
    }
  });

  if (totalWeight === 0) return 0;

  // Find the option with highest weighted support
  const maxWeight = Math.max(...Object.values(optionWeights));
  const maxWeightPercentage = maxWeight / totalWeight;

  // Consensus is the percentage of weighted votes for the winning option
  // adjusted for participation rate
  const participationRate = votes.length / totalEligibleVoters;
  const adjustedConsensus = maxWeightPercentage * participationRate;

  return Math.min(1.0, adjustedConsensus);
}

async function isSwarmCoordinator(ctx: any, agentId: Id<"agents">, swarmId: Id<"swarms">): Promise<boolean> {
  const swarm = await ctx.db.get(swarmId);
  return swarm?.coordinatorAgent === agentId;
}