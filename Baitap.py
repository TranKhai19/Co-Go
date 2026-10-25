"""
SPRINT 1: US-DATA-01 - THIẾT KẾ DATA SCHEMA & SPATIAL MODELS BẰNG PYTHON
Yêu cầu cài đặt thư viện:
  pip install sqlalchemy geoalchemy2 psycopg2-binary shapely
"""

import uuid
from datetime import datetime, timezone
import time

from sqlalchemy import (
    create_engine,
    Column,
    Integer,
    BigInteger,
    String,
    Float,
    Boolean,
    DateTime,
    ForeignKey,
    CheckConstraint,
    Index,
    select,
    cast
)
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import declarative_base, relationship, sessionmaker
from geoalchemy2 import Geometry, Geography
from geoalchemy2.functions import ST_DWithin, ST_Distance, ST_SetSRID, ST_MakePoint, ST_X, ST_Y

Base = declarative_base()

# NHIỆM VỤ 1 & 2: THIẾT KẾ 6 BẢNG (MODELS) VÀ RÀNG BUỘC (CONSTRAINTS)

class Profile(Base):
    """1. Bảng profiles: Hồ sơ người chơi (Liên kết auth.users qua UUID)"""
    __tablename__ = "profiles"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    username = Column(String(50), unique=True, nullable=False)
    display_name = Column(String(100), nullable=True)
    level = Column(Integer, default=1, nullable=False)
    exp = Column(BigInteger, default=0, nullable=False)
    created_at = Column(DateTime(timezone=True), default=lambda: datetime.now(timezone.utc), nullable=False)

    # Quan hệ 1 - N với lượt bắt
    catches = relationship("UserCatch", back_populates="user", cascade="all, delete-orphan")

    __table_args__ = (
        CheckConstraint("level >= 1", name="chk_profile_min_level"),
        CheckConstraint("exp >= 0", name="chk_profile_positive_exp"),
    )


class CoType(Base):
    """2. Bảng co_types: Danh mục sinh vật / Creature / Companion Types"""
    __tablename__ = "co_types"

    id = Column(Integer, primary_key=True, autoincrement=True)
    name = Column(String(100), unique=True, nullable=False)
    code_name = Column(String(50), unique=True, nullable=False)
    rarity = Column(String(20), nullable=False)  # COMMON, UNCOMMON, RARE, EPIC, LEGENDARY
    base_catch_rate = Column(Float, nullable=False)  # 0.001 -> 1.000
    model_asset_url = Column(String, nullable=True)
    created_at = Column(DateTime(timezone=True), default=lambda: datetime.now(timezone.utc), nullable=False)

    spawns = relationship("ActiveSpawn", back_populates="co_type")
    catches = relationship("UserCatch", back_populates="co_type")

    __table_args__ = (
        CheckConstraint("rarity IN ('COMMON', 'UNCOMMON', 'RARE', 'EPIC', 'LEGENDARY')", name="chk_valid_rarity"),
        CheckConstraint("base_catch_rate > 0.0 AND base_catch_rate <= 1.0", name="chk_valid_catch_rate"),
    )


class ActiveSpawn(Base):
    """
    3. Bảng active_spawns: Tọa độ điểm xuất hiện quái trên bản đồ
    Nhiệm vụ 2 & 3:
      - Cột location: Geometry(Point, srid=4326)
      - spatial_index=True: GeoAlchemy2 sẽ TỰ ĐỘNG TẠO GiST Index cho cột này!
    """
    __tablename__ = "active_spawns"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    co_type_id = Column(Integer, ForeignKey("co_types.id", ondelete="RESTRICT"), nullable=False)
    
    # PostGIS: geometry(Point, 4326) & Tự động tạo GiST Spatial Index (O(log N))
    location = Column(
        Geometry(geometry_type="POINT", srid=4326, spatial_index=True),
        nullable=False
    )
    
    spawned_at = Column(DateTime(timezone=True), default=lambda: datetime.now(timezone.utc), nullable=False)
    expires_at = Column(DateTime(timezone=True), nullable=False)
    is_active = Column(Boolean, default=True, nullable=False)

    co_type = relationship("CoType", back_populates="spawns")
    catches = relationship("UserCatch", back_populates="spawn")

    __table_args__ = (
        CheckConstraint("expires_at > spawned_at", name="chk_spawn_lifetime"),
        Index("idx_active_spawns_active_status", "is_active", "expires_at"),
    )


class UserCatch(Base):
    """4. Bảng user_catches: Lịch sử và hành động bắt quái của người chơi"""
    __tablename__ = "user_catches"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    user_id = Column(UUID(as_uuid=True), ForeignKey("profiles.id", ondelete="CASCADE"), nullable=False)
    co_type_id = Column(Integer, ForeignKey("co_types.id", ondelete="RESTRICT"), nullable=False)
    spawn_id = Column(UUID(as_uuid=True), ForeignKey("active_spawns.id", ondelete="SET NULL"), nullable=True)
    
    # Vị trí người chơi khi bắt (Point, 4326)
    catch_location = Column(
        Geometry(geometry_type="POINT", srid=4326, spatial_index=True),
        nullable=False
    )
    is_success = Column(Boolean, default=True, nullable=False)
    caught_at = Column(DateTime(timezone=True), default=lambda: datetime.now(timezone.utc), nullable=False)

    user = relationship("Profile", back_populates="catches")
    co_type = relationship("CoType", back_populates="catches")
    spawn = relationship("ActiveSpawn", back_populates="catches")
    rewards = relationship("Reward", back_populates="catch", cascade="all, delete-orphan")
    telemetry = relationship("CatchTelemetry", back_populates="catch", uselist=False, cascade="all, delete-orphan")


class Reward(Base):
    """5. Bảng rewards: Phần thưởng khi bắt thành công"""
    __tablename__ = "rewards"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    catch_id = Column(UUID(as_uuid=True), ForeignKey("user_catches.id", ondelete="CASCADE"), nullable=False)
    item_type = Column(String(50), nullable=False)  # EXP, COIN, CANDY
    amount = Column(Integer, nullable=False)
    created_at = Column(DateTime(timezone=True), default=lambda: datetime.now(timezone.utc), nullable=False)

    catch = relationship("UserCatch", back_populates="rewards")

    __table_args__ = (
        CheckConstraint("amount > 0", name="chk_positive_reward_amount"),
    )


class CatchTelemetry(Base):
    """6. Bảng catch_telemetry: Dữ liệu thiết bị gửi lên (Chống hack/GPS Spoofing)"""
    __tablename__ = "catch_telemetry"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    catch_id = Column(UUID(as_uuid=True), ForeignKey("user_catches.id", ondelete="CASCADE"), nullable=False)
    accuracy_meters = Column(Float, nullable=False)
    speed_mps = Column(Float, default=0.0, nullable=False)
    altitude_meters = Column(Float, nullable=True)
    is_mock_location = Column(Boolean, default=False, nullable=False)
    recorded_at = Column(DateTime(timezone=True), default=lambda: datetime.now(timezone.utc), nullable=False)

    catch = relationship("UserCatch", back_populates="telemetry")

    __table_args__ = (
        CheckConstraint("accuracy_meters >= 0.0", name="chk_valid_accuracy"),
        CheckConstraint("speed_mps >= 0.0", name="chk_valid_speed"),
    )

# NHIỆM VỤ 3 & DoD: TRUY VẤN SPATIAL TỐI ƯU DƯỚI 5MS BẰNG PYTHON

def query_nearby_spawns(session, user_lat: float, user_lng: float, radius_meters: float = 1000.0, limit: int = 50):
    """
    Hàm Python truy vấn các quái xung quanh người chơi bằng PostGIS Spatial Index (GiST).
    - Tự động tận dụng cấu trúc cây R-Tree O(log N).
    - Tính khoảng cách chính xác theo mét trên mặt cầu Trái Đất (Geography).
    - Đo benchmark thời gian thực thi (DoD < 5ms).
    """
    # Lưu ý: ST_MakePoint nhận (Longitude, Latitude)
    user_geo_point = cast(
        ST_SetSRID(ST_MakePoint(user_lng, user_lat), 4326),
        Geography
    )
    spawn_geo_point = cast(ActiveSpawn.location, Geography)

    # Câu truy vấn SQLAlchemy
    stmt = (
        select(
            ActiveSpawn.id.label("spawn_id"),
            CoType.name.label("name"),
            CoType.rarity.label("rarity"),
            ActiveSpawn.expires_at,
            ST_X(ActiveSpawn.location).label("lng"),
            ST_Y(ActiveSpawn.location).label("lat"),
            ST_Distance(spawn_geo_point, user_geo_point).label("distance_meters")
        )
        .join(CoType, ActiveSpawn.co_type_id == CoType.id)
        .where(
            ActiveSpawn.is_active.is_(True),
            ActiveSpawn.expires_at > datetime.now(timezone.utc),
            # ST_DWithin kích hoạt Spatial GiST Index
            ST_DWithin(spawn_geo_point, user_geo_point, radius_meters)
        )
        .order_by("distance_meters")
        .limit(limit)
    )

    # Đo thời gian thực thi
    start_time = time.perf_counter()
    results = session.execute(stmt).fetchall()
    execution_time_ms = (time.perf_counter() - start_time) * 1000

    return results, execution_time_ms