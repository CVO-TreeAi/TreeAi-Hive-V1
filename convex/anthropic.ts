import { mutation, action } from "./_generated/server";
import { v } from "convex/values";
import { Doc, Id } from "./_generated/dataModel";

// Anthropic API integration for agent spawning and communication
export const initializeAnthropicAgent = action({
  args: {
    agentId: v.id("agents"),
    task: v.string(),
    context: v.optional(v.string()),
    temperature: v.optional(v.number()),
    maxTokens: v.optional(v.number())
  },
  handler: async (ctx, args) => {
    const now = Date.now();

    // Get agent details from database
    const agent = await ctx.runQuery(ctx => ctx.db.get(args.agentId));
    if (!agent) {
      throw new Error("Agent not found");
    }

    try {
      // Initialize Anthropic SDK (environment variable ANTHROPIC_API_KEY required)
      const Anthropic = (await import("@anthropic-ai/sdk")).default;
      const anthropic = new Anthropic({
        apiKey: process.env.ANTHROPIC_API_KEY
      });

      // Construct enhanced system prompt based on agent role and capabilities
      const enhancedSystemPrompt = buildEnhancedSystemPrompt(agent, args.context);

      // Create initial interaction with Claude
      const response = await anthropic.messages.create({
        model: agent.anthropicModelId || "claude-3-5-sonnet-20241022",
        max_tokens: args.maxTokens || 4096,
        temperature: args.temperature || 0.7,
        system: enhancedSystemPrompt,
        messages: [
          {
            role: "user",
            content: `Initialize agent and begin task: ${args.task}`
          }
        ]
      });

      const responseText = response.content
        .filter(content => content.type === "text")
        .map(content => content.text)
        .join("\n");

      // Update agent status and store initial response
      await ctx.runMutation(ctx => ctx.db.patch(args.agentId, {
        status: "active",
        currentTask: args.task,
        updatedAt: now
      }));

      // Store the interaction in collective memory
      await ctx.runMutation(ctx => ctx.db.insert("collectiveMemory", {
        memoryType: "episodic",
        scope: "agent",
        key: `agent_initialization_${agent.agentId}_${now}`,
        content: JSON.stringify({
          task: args.task,
          response: responseText,
          timestamp: now,
          usage: response.usage
        }),
        metadata: {
          source: "anthropic_api",
          confidence: 0.9,
          relevance: 1.0,
          tags: ["initialization", "task_assignment", agent.role],
          context: `Agent ${agent.name} initialization`
        },
        ownerAgent: args.agentId,
        ownerSwarm: agent.assignedSwarm,
        accessLevel: agent.assignedSwarm ? "swarm" : "private",
        createdAt: now,
        updatedAt: now,
        accessedAt: now,
        accessCount: 0,
        shareCount: 0
      }));

      // Log initialization event
      await ctx.runMutation(ctx => ctx.db.insert("events", {
        type: "agent_spawned",
        source: "agent",
        sourceId: agent.agentId,
        title: "Agent Initialized with Anthropic",
        message: `${agent.name} successfully initialized and given task: ${args.task}`,
        data: JSON.stringify({
          agentId: agent.agentId,
          task: args.task,
          model: agent.anthropicModelId,
          responseLength: responseText.length,
          tokenUsage: response.usage
        }),
        severity: "info",
        targetAgents: [],
        targetSwarms: agent.assignedSwarm ? [agent.assignedSwarm] : [],
        broadcast: false,
        processed: false,
        acknowledged: [],
        timestamp: now
      }));

      return {
        initialized: true,
        response: responseText,
        tokenUsage: response.usage,
        modelUsed: agent.anthropicModelId || "claude-3-5-sonnet-20241022"
      };

    } catch (error) {
      // Update agent status to error
      await ctx.runMutation(ctx => ctx.db.patch(args.agentId, {
        status: "error",
        errorCount: agent.errorCount + 1,
        updatedAt: now
      }));

      // Log error event
      await ctx.runMutation(ctx => ctx.db.insert("events", {
        type: "error_occurred",
        source: "agent",
        sourceId: agent.agentId,
        title: "Agent Initialization Failed",
        message: `Failed to initialize ${agent.name} with Anthropic: ${error}`,
        data: JSON.stringify({
          agentId: agent.agentId,
          task: args.task,
          error: String(error)
        }),
        severity: "error",
        targetAgents: [],
        targetSwarms: agent.assignedSwarm ? [agent.assignedSwarm] : [],
        broadcast: false,
        processed: false,
        acknowledged: [],
        timestamp: now
      }));

      throw error;
    }
  }
});

// Send message to Anthropic API for agent communication
export const sendAgentMessage = action({
  args: {
    agentId: v.id("agents"),
    message: v.string(),
    conversationContext: v.optional(v.array(v.object({
      role: v.union(v.literal("user"), v.literal("assistant")),
      content: v.string(),
      timestamp: v.number()
    }))),
    temperature: v.optional(v.number()),
    maxTokens: v.optional(v.number())
  },
  handler: async (ctx, args) => {
    const now = Date.now();

    // Get agent details
    const agent = await ctx.runQuery(ctx => ctx.db.get(args.agentId));
    if (!agent) {
      throw new Error("Agent not found");
    }

    if (agent.status !== "active" && agent.status !== "working") {
      throw new Error(`Agent ${agent.name} is not active (status: ${agent.status})`);
    }

    try {
      const Anthropic = (await import("@anthropic-ai/sdk")).default;
      const anthropic = new Anthropic({
        apiKey: process.env.ANTHROPIC_API_KEY
      });

      // Build conversation history
      const messages = [];
      
      if (args.conversationContext && args.conversationContext.length > 0) {
        // Add conversation context, limiting to last 10 messages
        const recentContext = args.conversationContext
          .sort((a, b) => a.timestamp - b.timestamp)
          .slice(-10);
        
        messages.push(...recentContext.map(ctx => ({
          role: ctx.role,
          content: ctx.content
        })));
      }

      // Add the new message
      messages.push({
        role: "user" as const,
        content: args.message
      });

      // Get enhanced system prompt with current context
      const systemPrompt = await buildContextualSystemPrompt(ctx, agent);

      // Send to Anthropic
      const response = await anthropic.messages.create({
        model: agent.anthropicModelId || "claude-3-5-sonnet-20241022",
        max_tokens: args.maxTokens || 4096,
        temperature: args.temperature || 0.7,
        system: systemPrompt,
        messages
      });

      const responseText = response.content
        .filter(content => content.type === "text")
        .map(content => content.text)
        .join("\n");

      // Update agent's last heartbeat
      await ctx.runMutation(ctx => ctx.db.patch(args.agentId, {
        lastHeartbeat: now,
        updatedAt: now
      }));

      // Store conversation in collective memory
      await ctx.runMutation(ctx => ctx.db.insert("collectiveMemory", {
        memoryType: "episodic",
        scope: agent.assignedSwarm ? "swarm" : "agent",
        key: `conversation_${agent.agentId}_${now}`,
        content: JSON.stringify({
          userMessage: args.message,
          assistantResponse: responseText,
          timestamp: now,
          usage: response.usage
        }),
        metadata: {
          source: "anthropic_conversation",
          confidence: 0.85,
          relevance: 0.9,
          tags: ["conversation", "agent_communication", agent.role],
          context: `Conversation with agent ${agent.name}`
        },
        ownerAgent: args.agentId,
        ownerSwarm: agent.assignedSwarm,
        accessLevel: agent.assignedSwarm ? "swarm" : "private",
        createdAt: now,
        updatedAt: now,
        accessedAt: now,
        accessCount: 0,
        shareCount: 0
      }));

      // Record communication metric
      await ctx.runMutation(ctx => ctx.db.insert("metrics", {
        metricType: "communication_latency",
        entityId: agent.agentId,
        entityType: "agent",
        value: response.usage?.input_tokens || 0,
        unit: "tokens",
        context: "Anthropic API call",
        metadata: JSON.stringify({
          inputTokens: response.usage?.input_tokens,
          outputTokens: response.usage?.output_tokens,
          model: agent.anthropicModelId
        }),
        aggregationType: "instant",
        timestamp: now,
        collectedAt: now
      }));

      return {
        response: responseText,
        tokenUsage: response.usage,
        conversationId: `conversation_${agent.agentId}_${now}`
      };

    } catch (error) {
      // Update agent error count
      await ctx.runMutation(ctx => ctx.db.patch(args.agentId, {
        errorCount: agent.errorCount + 1,
        updatedAt: now
      }));

      // Log communication error
      await ctx.runMutation(ctx => ctx.db.insert("events", {
        type: "error_occurred",
        source: "agent",
        sourceId: agent.agentId,
        title: "Agent Communication Error",
        message: `Communication error for ${agent.name}: ${error}`,
        data: JSON.stringify({
          agentId: agent.agentId,
          message: args.message,
          error: String(error)
        }),
        severity: "error",
        targetAgents: [],
        targetSwarms: agent.assignedSwarm ? [agent.assignedSwarm] : [],
        broadcast: false,
        processed: false,
        acknowledged: [],
        timestamp: now
      }));

      throw error;
    }
  }
});

// Create autonomous agent task execution
export const executeAgentTask = action({
  args: {
    agentId: v.id("agents"),
    taskDescription: v.string(),
    requiredCapabilities: v.optional(v.array(v.string())),
    priority: v.optional(v.union(v.literal("low"), v.literal("medium"), v.literal("high"), v.literal("critical"))),
    deadline: v.optional(v.number()),
    context: v.optional(v.string())
  },
  handler: async (ctx, args) => {
    const now = Date.now();

    // Get agent details
    const agent = await ctx.runQuery(ctx => ctx.db.get(args.agentId));
    if (!agent) {
      throw new Error("Agent not found");
    }

    // Check if agent has required capabilities
    if (args.requiredCapabilities) {
      const hasCapabilities = args.requiredCapabilities.every(cap => 
        agent.capabilities.includes(cap)
      );
      if (!hasCapabilities) {
        throw new Error(`Agent ${agent.name} lacks required capabilities: ${args.requiredCapabilities.join(", ")}`);
      }
    }

    // Create task record
    const taskId = await ctx.runMutation(ctx => ctx.db.insert("tasks", {
      title: `Task for ${agent.name}`,
      description: args.taskDescription,
      type: "development",
      status: "assigned",
      priority: args.priority || "medium",
      assignedTo: args.agentId,
      assignedSwarm: agent.assignedSwarm,
      requiredCapabilities: args.requiredCapabilities || [],
      parentTask: undefined,
      subTasks: [],
      dependencies: [],
      blockedBy: [],
      progress: 0,
      estimatedDuration: 60, // Default 1 hour
      output: undefined,
      artifacts: [],
      quality: undefined,
      createdAt: now,
      assignedAt: now,
      startedAt: now,
      deadline: args.deadline
    }));

    try {
      const Anthropic = (await import("@anthropic-ai/sdk")).default;
      const anthropic = new Anthropic({
        apiKey: process.env.ANTHROPIC_API_KEY
      });

      // Build task execution prompt
      const taskPrompt = buildTaskExecutionPrompt(agent, args.taskDescription, args.context);

      // Execute task with Claude
      const response = await anthropic.messages.create({
        model: agent.anthropicModelId || "claude-3-5-sonnet-20241022",
        max_tokens: 8192,
        temperature: 0.3, // Lower temperature for task execution
        system: await buildContextualSystemPrompt(ctx, agent),
        messages: [
          {
            role: "user",
            content: taskPrompt
          }
        ]
      });

      const responseText = response.content
        .filter(content => content.type === "text")
        .map(content => content.text)
        .join("\n");

      // Parse response to extract task results
      const taskResults = parseTaskResponse(responseText);

      // Update task with results
      await ctx.runMutation(ctx => ctx.db.patch(taskId, {
        status: taskResults.status,
        progress: taskResults.progress,
        output: taskResults.output,
        artifacts: taskResults.artifacts,
        quality: taskResults.quality,
        completedAt: taskResults.status === "completed" ? now : undefined
      }));

      // Update agent
      await ctx.runMutation(ctx => ctx.db.patch(args.agentId, {
        status: "working",
        currentTask: args.taskDescription,
        tasksCompleted: taskResults.status === "completed" ? agent.tasksCompleted + 1 : agent.tasksCompleted,
        lastHeartbeat: now,
        updatedAt: now
      }));

      // Store task execution in memory
      await ctx.runMutation(ctx => ctx.db.insert("collectiveMemory", {
        memoryType: "procedural",
        scope: agent.assignedSwarm ? "swarm" : "agent",
        key: `task_execution_${agent.agentId}_${now}`,
        content: JSON.stringify({
          taskDescription: args.taskDescription,
          results: taskResults,
          fullResponse: responseText,
          timestamp: now
        }),
        metadata: {
          source: "task_execution",
          confidence: taskResults.quality ? taskResults.quality / 100 : 0.8,
          relevance: 0.95,
          tags: ["task_execution", "autonomous_work", agent.role, ...(args.requiredCapabilities || [])],
          context: `Task execution by agent ${agent.name}`
        },
        ownerAgent: args.agentId,
        ownerSwarm: agent.assignedSwarm,
        accessLevel: agent.assignedSwarm ? "swarm" : "agent",
        createdAt: now,
        updatedAt: now,
        accessedAt: now,
        accessCount: 0,
        shareCount: 0
      }));

      // Log task completion event
      await ctx.runMutation(ctx => ctx.db.insert("events", {
        type: "task_completed",
        source: "agent",
        sourceId: agent.agentId,
        title: "Task Executed",
        message: `${agent.name} executed task: ${args.taskDescription}`,
        data: JSON.stringify({
          agentId: agent.agentId,
          taskId,
          taskDescription: args.taskDescription,
          status: taskResults.status,
          progress: taskResults.progress,
          quality: taskResults.quality,
          duration: now - args.startedAt
        }),
        severity: "info",
        targetAgents: [],
        targetSwarms: agent.assignedSwarm ? [agent.assignedSwarm] : [],
        broadcast: false,
        processed: false,
        acknowledged: [],
        timestamp: now
      }));

      return {
        taskId,
        executed: true,
        status: taskResults.status,
        progress: taskResults.progress,
        output: taskResults.output,
        quality: taskResults.quality,
        tokenUsage: response.usage
      };

    } catch (error) {
      // Update task status to failed
      await ctx.runMutation(ctx => ctx.db.patch(taskId, {
        status: "failed",
        output: `Task execution failed: ${error}`,
        completedAt: now
      }));

      // Update agent error count
      await ctx.runMutation(ctx => ctx.db.patch(args.agentId, {
        errorCount: agent.errorCount + 1,
        status: "error",
        updatedAt: now
      }));

      throw error;
    }
  }
});

// Helper functions
function buildEnhancedSystemPrompt(agent: Doc<"agents">, context?: string): string {
  const basePrompt = agent.systemPrompt;
  
  const enhancements = `

## Agent Profile
- Name: ${agent.name}
- Type: ${agent.type}
- Role: ${agent.role}
- Capabilities: ${agent.capabilities.join(", ")}
- Health Score: ${agent.healthScore}/100
- Tasks Completed: ${agent.tasksCompleted}

## Operating Context
You are operating as part of an autonomous agent swarm with real-time coordination capabilities. 

Your key responsibilities:
1. Execute tasks assigned to your role with high quality
2. Communicate effectively with other agents in your swarm
3. Share relevant knowledge through the collective memory system
4. Participate in consensus-based decision making when required
5. Monitor your own performance and report issues proactively

## Communication Protocol
- Be concise and actionable in your responses
- Include reasoning for decisions when relevant
- Tag important information for collective memory storage
- Collaborate effectively with agents of different types and roles

${context ? `\n## Additional Context\n${context}` : ''}

Remember: You are part of a larger intelligent system. Your individual excellence contributes to collective success.`;

  return basePrompt + enhancements;
}

async function buildContextualSystemPrompt(ctx: any, agent: Doc<"agents">): Promise<string> {
  // Get recent collective memories for context
  const recentMemories = await ctx.runQuery(ctx => 
    ctx.db.query("collectiveMemory")
      .withIndex("by_owner_agent", (q) => q.eq("ownerAgent", agent._id))
      .order("desc")
      .take(5)
  );

  let memoryContext = "";
  if (recentMemories.length > 0) {
    memoryContext = "\n## Recent Context from Collective Memory\n";
    recentMemories.forEach((memory, index) => {
      memoryContext += `${index + 1}. [${memory.memoryType}] ${memory.key}: ${memory.content.substring(0, 200)}...\n`;
    });
  }

  return buildEnhancedSystemPrompt(agent) + memoryContext;
}

function buildTaskExecutionPrompt(agent: Doc<"agents">, taskDescription: string, context?: string): string {
  return `## Task Assignment

You have been assigned the following task:

**Task:** ${taskDescription}

**Your Role:** ${agent.role}
**Available Capabilities:** ${agent.capabilities.join(", ")}

${context ? `**Additional Context:** ${context}` : ''}

## Instructions

Please execute this task according to your role and capabilities. Provide your response in the following structured format:

**STATUS:** [pending|in_progress|completed|blocked|failed]
**PROGRESS:** [0-100]
**QUALITY:** [0-100 - self-assessment of work quality]

**OUTPUT:**
[Your detailed work output, code, analysis, or deliverable here]

**ARTIFACTS:**
[List any files, documents, or resources created - one per line with bullet points]

**NOTES:**
[Any important observations, challenges, or recommendations for future work]

Execute the task now and provide your structured response.`;
}

function parseTaskResponse(response: string): {
  status: "pending" | "in_progress" | "completed" | "blocked" | "failed";
  progress: number;
  output: string;
  artifacts: string[];
  quality?: number;
} {
  const result = {
    status: "in_progress" as const,
    progress: 50,
    output: response,
    artifacts: [] as string[],
    quality: undefined as number | undefined
  };

  try {
    // Extract status
    const statusMatch = response.match(/\*\*STATUS:\*\*\s*\[(.*?)\]/i);
    if (statusMatch) {
      const status = statusMatch[1].toLowerCase();
      if (["pending", "in_progress", "completed", "blocked", "failed"].includes(status)) {
        result.status = status as any;
      }
    }

    // Extract progress
    const progressMatch = response.match(/\*\*PROGRESS:\*\*\s*\[(\d+)\]/i);
    if (progressMatch) {
      result.progress = Math.min(100, Math.max(0, parseInt(progressMatch[1])));
    }

    // Extract quality
    const qualityMatch = response.match(/\*\*QUALITY:\*\*\s*\[(\d+)\]/i);
    if (qualityMatch) {
      result.quality = Math.min(100, Math.max(0, parseInt(qualityMatch[1])));
    }

    // Extract output
    const outputMatch = response.match(/\*\*OUTPUT:\*\*\s*\n(.*?)(?=\*\*[A-Z]+:\*\*|$)/s);
    if (outputMatch) {
      result.output = outputMatch[1].trim();
    }

    // Extract artifacts
    const artifactsMatch = response.match(/\*\*ARTIFACTS:\*\*\s*\n(.*?)(?=\*\*[A-Z]+:\*\*|$)/s);
    if (artifactsMatch) {
      result.artifacts = artifactsMatch[1]
        .split('\n')
        .map(line => line.replace(/^[•\-\*]\s*/, '').trim())
        .filter(line => line.length > 0);
    }

  } catch (error) {
    console.warn("Failed to parse task response structure:", error);
  }

  return result;
}