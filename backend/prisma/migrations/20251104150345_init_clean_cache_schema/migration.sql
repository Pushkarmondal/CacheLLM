/*
  Warnings:

  - You are about to drop the column `name` on the `Cache` table. All the data in the column will be lost.
  - You are about to drop the column `vector` on the `Cache` table. All the data in the column will be lost.
  - A unique constraint covering the columns `[cacheKey]` on the table `Cache` will be added. If there are existing duplicate values, this will fail.
  - Added the required column `cacheKey` to the `Cache` table without a default value. This is not possible if the table is not empty.
  - Added the required column `provider` to the `Cache` table without a default value. This is not possible if the table is not empty.

*/
-- DropIndex
DROP INDEX "public"."Cache_name_key";

-- AlterTable
ALTER TABLE "Cache" DROP COLUMN "name",
DROP COLUMN "vector",
ADD COLUMN     "cacheKey" TEXT NOT NULL,
ADD COLUMN     "embeddingHash" TEXT,
ADD COLUMN     "provider" TEXT NOT NULL,
ADD COLUMN     "ttlSeconds" INTEGER,
ADD COLUMN     "vectorId" TEXT,
ALTER COLUMN "similarity" DROP NOT NULL;

-- CreateTable
CREATE TABLE "CacheLog" (
    "id" SERIAL NOT NULL,
    "provider" TEXT NOT NULL,
    "model" TEXT NOT NULL,
    "prompt" TEXT NOT NULL,
    "response" TEXT NOT NULL,
    "cached" BOOLEAN NOT NULL,
    "cacheKey" TEXT NOT NULL,
    "cacheHitType" TEXT,
    "similarity" DOUBLE PRECISION,
    "tokensUsed" INTEGER,
    "costUSD" DOUBLE PRECISION,
    "latencyMs" INTEGER NOT NULL,
    "requestId" TEXT,
    "ipAddress" TEXT,
    "userId" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "CacheLog_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "CacheLog_createdAt_idx" ON "CacheLog"("createdAt");

-- CreateIndex
CREATE INDEX "CacheLog_model_idx" ON "CacheLog"("model");

-- CreateIndex
CREATE INDEX "CacheLog_cached_idx" ON "CacheLog"("cached");

-- CreateIndex
CREATE UNIQUE INDEX "Cache_cacheKey_key" ON "Cache"("cacheKey");

-- CreateIndex
CREATE INDEX "Cache_model_idx" ON "Cache"("model");

-- CreateIndex
CREATE INDEX "Cache_createdAt_idx" ON "Cache"("createdAt");
