# Graphic Design Marketplace - Clarity Smart Contract

A decentralized marketplace smart contract for buying and selling graphic designs on the Stacks blockchain.

## Overview

This contract enables designers to list and sell their work while buyers can purchase designs with automatic payment distribution, ratings, and permanent ownership verification.

**Key Stats**: 285 lines | 2.5% platform fee | 1 STX minimum price

---

## Features

### ✅ Core Functionality
- **Designer Registration** - Create on-chain profiles with reputation tracking
- **Design Listings** - Upload with metadata, pricing, and IPFS file hashes
- **Secure Purchases** - Automatic STX distribution (97.5% designer, 2.5% platform)
- **Exclusive Sales** - One-time purchases with auto-deactivation
- **Rating System** - 5-star reviews with comments (buyers only)
- **Price Management** - Update pricing and toggle active status
- **Revenue Tracking** - Real-time sales, earnings, and rating statistics

### 🔒 Security Features
- Authorization checks (designers control their listings)
- Self-purchase prevention
- Duplicate rating prevention
- Minimum price validation (1 STX)
- Exclusive sale enforcement

---

## Quick Start

### 1. Register as Designer
```clarity
(contract-call? .design-marketplace register-designer)
