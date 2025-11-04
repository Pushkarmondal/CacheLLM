import {z} from "zod"

export const chatSchema = z.object({
    name: z.string(),
    prompt:  z.string(),
    model: z.string(),
    temperature: z.number().optional(),
})

