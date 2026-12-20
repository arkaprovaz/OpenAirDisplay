package main

import (
	"math"
	"time"
)

// Pixel dimensions represent the receiver's device-pixel viewport. DPR
// selects the macOS point scale separately from the transmitted raster.
type measurement struct {
	Width, Height int
	DPR           float64
}

type mode struct{ Width, Height, Scale int }

const fullBudget = 3840 * 2160
const reducedBudget = 1920 * 1080

func (m measurement) valid() bool {
	return m.Width >= 320 && m.Height >= 320 && m.Width <= 32768 && m.Height <= 32768 &&
		m.Width <= 4*m.Height && m.Height <= 4*m.Width && m.DPR >= 0.2 && m.DPR <= 10
}

func (m measurement) fit(budget int) mode {
	w, h := float64(m.Width), float64(m.Height)
	factor := min(1., 3840/max(w, h), math.Sqrt(float64(budget)/(w*h)))
	// 4:2:0 requires even dimensions. For downscaling choose the
	// closest aspect ratio within a small band below the pixel budget.
	best := mode{}
	score := math.Inf(1)
	for x := 0; x <= 12; x++ {
		width := int(w*factor)/2*2 - x*2
		height := int(math.Round(float64(width)*h/w/2)) * 2
		if width < 320 || height < 320 || height > 3840 || width*height > budget || height > m.Height {
			continue
		}
		cost := math.Abs(float64(width)/float64(height)*h/w-1) + .00001*float64(x)
		if score > cost {
			best = mode{width, height, 1}
			score = cost
		}
		if cost == 0 {
			break
		}
	}
	if best.Width == 0 {
		best = mode{int(w*factor) / 2 * 2, int(h*factor) / 2 * 2, 1}
	}
	if (m.DPR*factor >= 1.7 || (m.DPR >= 1.5 && min(best.Width, best.Height) >= 1800)) && min(best.Width, best.Height) >= 1200 && max(best.Width, best.Height) >= 1920 {
		best.Scale = 2
	}
	return best
}

// All sizing fields are guarded by host.mu. Throttle reconfiguration even
// for an authenticated peer, and reject late requests from an older viewport.
func (p *peer) resize(m measurement, seq uint64, reduce bool) int {
	if !m.valid() || seq == 0 || seq <= p.sequence {
		return 400
	}
	budget := fullBudget
	if reduce || p.reduced {
		budget = reducedBudget
	}
	next := m.fit(budget)
	if next != p.size && time.Since(p.changed) < 1300*time.Millisecond {
		return 429
	}
	p.sequence = seq
	p.request = m
	p.reduced = budget == reducedBudget
	if next != p.size {
		p.size = next
		p.changed = time.Now()
		p.force.Store(true)
	}
	return 200
}
