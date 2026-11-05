-- ============================================================================
-- Migration: 20261105_user_feedbacks.sql
-- Description: Bảng lưu trữ phản hồi (Feedback) và báo lỗi từ người dùng kèm
--              trường email admin trả lời và trạng thái xử lý
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.user_feedbacks (
    id text PRIMARY KEY,
    user_id uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
    student_id text,
    display_name text,
    category text NOT NULL,
    message text NOT NULL,
    user_contact_email text,
    admin_reply_email text DEFAULT 'storkhunting@gmail.com',
    admin_reply text,
    admin_replied_at timestamptz,
    status text DEFAULT 'pending', -- 'pending', 'replied', 'resolved'
    created_at timestamptz DEFAULT now()
);

-- Index tra cứu nhanh
CREATE INDEX IF NOT EXISTS idx_user_feedbacks_status ON public.user_feedbacks(status);
CREATE INDEX IF NOT EXISTS idx_user_feedbacks_created_at ON public.user_feedbacks(created_at DESC);

-- RLS Security: Người dùng được tạo feedback, Admin được đọc & cập nhật câu trả lời
ALTER TABLE public.user_feedbacks ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Anyone can create feedback"
    ON public.user_feedbacks FOR INSERT
    WITH CHECK (true);

CREATE POLICY "Users can read own feedback and Admins can read all"
    ON public.user_feedbacks FOR SELECT
    USING (
        auth.uid() = user_id
        OR EXISTS (
            SELECT 1 FROM public.profiles
            WHERE profiles.id = auth.uid()
            AND profiles.email IN ('tdk1902@gmail.com', 'tranduykhai@dtu.edu.vn')
        )
    );

CREATE POLICY "Admins can update feedback response"
    ON public.user_feedbacks FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM public.profiles
            WHERE profiles.id = auth.uid()
            AND profiles.email IN ('tdk1902@gmail.com', 'tranduykhai@dtu.edu.vn')
        )
    );

